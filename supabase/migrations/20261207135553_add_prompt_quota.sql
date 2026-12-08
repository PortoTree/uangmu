create table if not exists public.prompt_quota_usage (
	user_id uuid not null references auth.users (id) on delete cascade,
	quota_day date not null,
	prompt_count integer not null default 0 check (prompt_count >= 0),
	updated_at timestamptz not null default now(),
	primary key (user_id, quota_day)
);

create table if not exists public.prompt_quota_requests (
	user_id uuid not null,
	request_id uuid not null,
	quota_day date not null,
	synthesis_used boolean not null default false,
	created_at timestamptz not null default now(),
	primary key (user_id, request_id),
	foreign key (user_id, quota_day)
		references public.prompt_quota_usage (user_id, quota_day)
		on delete cascade
);

alter table public.prompt_quota_usage enable row level security;
alter table public.prompt_quota_requests enable row level security;

revoke all on table public.prompt_quota_usage from public, anon, authenticated;
revoke all on table public.prompt_quota_requests from public, anon, authenticated;
grant all on table public.prompt_quota_usage to service_role;
grant all on table public.prompt_quota_requests to service_role;

create or replace function public.reserve_prompt_quota(
	p_user_id uuid,
	p_quota_day date,
	p_daily_limit integer,
	p_request_id uuid,
	p_call_kind text
)
returns table (
	is_allowed boolean,
	prompts_used integer,
	prompt_limit integer
)
language plpgsql
set search_path = ''
as $$
declare
	v_used integer;
	v_synthesis_used boolean;
begin
	if p_daily_limit not in (5, 15) then
		raise exception 'Unsupported daily prompt limit';
	end if;

	if p_call_kind = 'primary' then
		insert into public.prompt_quota_usage as usage (
			user_id,
			quota_day,
			prompt_count,
			updated_at
		)
		values (p_user_id, p_quota_day, 1, now())
		on conflict (user_id, quota_day) do update
			set prompt_count = usage.prompt_count + 1,
					updated_at = now()
			where usage.prompt_count < p_daily_limit
		returning prompt_count into v_used;

		if v_used is null then
			select usage.prompt_count into v_used
			from public.prompt_quota_usage as usage
			where usage.user_id = p_user_id
				and usage.quota_day = p_quota_day;
			return query select false, coalesce(v_used, 0), p_daily_limit;
			return;
		end if;

		insert into public.prompt_quota_requests (
			user_id,
			request_id,
			quota_day
		)
		values (p_user_id, p_request_id, p_quota_day)
		on conflict (user_id, request_id) do nothing;

		if not found then
			update public.prompt_quota_usage as usage
			set prompt_count = greatest(usage.prompt_count - 1, 0),
					updated_at = now()
			where usage.user_id = p_user_id
				and usage.quota_day = p_quota_day;
			select usage.prompt_count into v_used
			from public.prompt_quota_usage as usage
			where usage.user_id = p_user_id
				and usage.quota_day = p_quota_day;
			return query select false, coalesce(v_used, 0), p_daily_limit;
			return;
		end if;

		return query select true, v_used, p_daily_limit;
		return;
	end if;

	if p_call_kind = 'synthesis' then
		select request.synthesis_used into v_synthesis_used
		from public.prompt_quota_requests as request
		where request.user_id = p_user_id
			and request.request_id = p_request_id
			and request.quota_day = p_quota_day
		for update;

		if not found or v_synthesis_used then
			select usage.prompt_count into v_used
			from public.prompt_quota_usage as usage
			where usage.user_id = p_user_id
				and usage.quota_day = p_quota_day;
			return query select false, coalesce(v_used, 0), p_daily_limit;
			return;
		end if;

		update public.prompt_quota_requests as request
		set synthesis_used = true
		where request.user_id = p_user_id
			and request.request_id = p_request_id;

		select usage.prompt_count into v_used
		from public.prompt_quota_usage as usage
		where usage.user_id = p_user_id
			and usage.quota_day = p_quota_day;
		return query select true, coalesce(v_used, 0), p_daily_limit;
		return;
	end if;

	raise exception 'Unsupported prompt call kind';
end;
$$;

revoke all on function public.reserve_prompt_quota(uuid, date, integer, uuid, text)
	from public, anon, authenticated;
grant execute on function public.reserve_prompt_quota(uuid, date, integer, uuid, text)
	to service_role;

create or replace function public.release_prompt_quota(
	p_user_id uuid,
	p_quota_day date,
	p_request_id uuid
)
returns boolean
language plpgsql
set search_path = ''
as $$
declare
	v_released boolean := false;
begin
	delete from public.prompt_quota_requests as request
	where request.user_id = p_user_id
		and request.request_id = p_request_id
		and request.quota_day = p_quota_day
		and request.synthesis_used = false;
	v_released := found;

	if v_released then
		update public.prompt_quota_usage as usage
		set prompt_count = greatest(usage.prompt_count - 1, 0),
				updated_at = now()
		where usage.user_id = p_user_id
			and usage.quota_day = p_quota_day;
	end if;

	return v_released;
end;
$$;

revoke all on function public.release_prompt_quota(uuid, date, uuid)
	from public, anon, authenticated;
grant execute on function public.release_prompt_quota(uuid, date, uuid)
	to service_role;
