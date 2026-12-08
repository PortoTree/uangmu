const corsHeaders = {
  "access-control-allow-headers": "authorization, apikey, content-type",
  "access-control-allow-methods": "POST, OPTIONS",
  "access-control-max-age": "86400",
};

const requestIdPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const maxRequestBytes = 14 * 1024 * 1024;
const maxOutputTokens = 1400;

type AuthUser = {
  id: string;
  email?: string | null;
  email_confirmed_at?: string | null;
  is_anonymous?: boolean;
};

type QuotaResult = {
  is_allowed: boolean;
  prompts_used: number;
  prompt_limit: number;
};

function response(
  body: unknown,
  status = 200,
  extraHeaders: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "content-type": "application/json; charset=utf-8",
      ...extraHeaders,
    },
  });
}

function getWibDay(date: Date): string {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Jakarta",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(date);
  const part = (type: string) => parts.find((item) => item.type === type)?.value ?? "";
  return `${part("year")}-${part("month")}-${part("day")}`;
}

function getNextWibReset(date: Date): string {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Jakarta",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(date);
  const part = (type: string) => Number(parts.find((item) => item.type === type)?.value);
  const nextJakartaDay = Date.UTC(part("year"), part("month") - 1, part("day") + 1);
  return new Date(nextJakartaDay - 7 * 60 * 60 * 1000).toISOString();
}

function getKeys(): string[] {
  const keys = Array.from({ length: 9 }, (_, index) =>
    Deno.env.get(`GEMINI_API_KEY_${index + 1}`)?.trim() ?? "",
  ).filter(Boolean);
  const poolApproved = Deno.env.get("GEMINI_PROJECT_POOL_APPROVED") === "true";
  return poolApproved ? keys : keys.slice(0, 1);
}

async function getAuthenticatedUser(
  accessToken: string,
  supabaseUrl: string,
  publishableKey: string,
): Promise<AuthUser | null> {
  const result = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: {
      apikey: publishableKey,
      authorization: `Bearer ${accessToken}`,
    },
  });
  if (!result.ok) return null;
  return await result.json() as AuthUser;
}

async function reserveQuota(
  args: {
    userId: string;
    day: string;
    dailyLimit: number;
    requestId: string;
    callKind: "primary" | "synthesis";
  },
  supabaseUrl: string,
  serviceRoleKey: string,
): Promise<QuotaResult> {
  const result = await fetch(`${supabaseUrl}/rest/v1/rpc/reserve_prompt_quota`, {
    method: "POST",
    headers: {
      apikey: serviceRoleKey,
      authorization: `Bearer ${serviceRoleKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      p_user_id: args.userId,
      p_quota_day: args.day,
      p_daily_limit: args.dailyLimit,
      p_request_id: args.requestId,
      p_call_kind: args.callKind,
    }),
  });
  if (!result.ok) throw new Error("Quota service unavailable.");
  const data = await result.json();
  const row = Array.isArray(data) ? data[0] : data;
  if (!row || typeof row.is_allowed !== "boolean") {
    throw new Error("Invalid quota response.");
  }
  return row as QuotaResult;
}

async function releasePrimaryQuota(
  userId: string,
  day: string,
  requestId: string,
  supabaseUrl: string,
  serviceRoleKey: string,
): Promise<void> {
  await fetch(`${supabaseUrl}/rest/v1/rpc/release_prompt_quota`, {
    method: "POST",
    headers: {
      apikey: serviceRoleKey,
      authorization: `Bearer ${serviceRoleKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      p_user_id: userId,
      p_quota_day: day,
      p_request_id: requestId,
    }),
  });
}

function withQuotaHeaders(
  used: number,
  limit: number,
  resetAt: string,
): Record<string, string> {
  return {
    "x-prompt-quota-used": String(used),
    "x-prompt-quota-limit": String(limit),
    "x-prompt-quota-remaining": String(Math.max(limit - used, 0)),
    "x-prompt-quota-reset": resetAt,
  };
}

async function callGemini(
  request: Record<string, unknown>,
  keys: string[],
  model: string,
): Promise<Response> {
  const poolApproved = Deno.env.get("GEMINI_PROJECT_POOL_APPROVED") === "true";
  const start = poolApproved ? Math.floor(Math.random() * keys.length) : 0;
  const orderedKeys = keys.map((_, index) => keys[(start + index) % keys.length]);
  let lastError = "Gemini service unavailable.";

  for (let index = 0; index < orderedKeys.length; index++) {
    let upstream: Response;
    try {
      upstream = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
        {
          method: "POST",
          headers: {
            "content-type": "application/json",
            "x-goog-api-key": orderedKeys[index],
          },
          body: JSON.stringify(request),
          signal: AbortSignal.timeout(45000),
        },
      );
    } catch (error) {
      lastError = error instanceof Error ? error.message : lastError;
      if (!poolApproved || index === orderedKeys.length - 1) break;
      continue;
    }

    if (upstream.ok) return upstream;

    const body = await upstream.text();
    if (upstream.status === 429) {
      return response({
        code: "PROVIDER_QUOTA_EXHAUSTED",
        message: "Kapasitas Gemini sedang mencapai batas. Coba lagi setelah quota project tersedia.",
      }, 503);
    }

    if (upstream.status >= 500 && poolApproved && index < orderedKeys.length - 1) {
      lastError = `Gemini transient error (${upstream.status}).`;
      continue;
    }

    return response({
      code: "GEMINI_REQUEST_FAILED",
      message: body.slice(0, 600),
    }, 502);
  }

  throw new Error(lastError);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return response({ code: "METHOD_NOT_ALLOWED" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.replace(/\/$/, "");
  const publishableKey = Deno.env.get("SUPABASE_ANON_KEY") ??
    Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    Deno.env.get("SUPABASE_SECRET_KEY");
  if (!supabaseUrl || !publishableKey || !serviceRoleKey) {
    return response({ code: "BACKEND_NOT_CONFIGURED" }, 503);
  }

  const authorization = request.headers.get("authorization") ?? "";
  const accessToken = authorization.replace(/^Bearer\s+/i, "").trim();
  if (!accessToken) return response({ code: "AUTH_REQUIRED" }, 401);

  const user = await getAuthenticatedUser(accessToken, supabaseUrl, publishableKey);
  if (!user?.id) return response({ code: "AUTH_REQUIRED" }, 401);

  const isVerifiedAccount =
    user.is_anonymous !== true && Boolean(user.email_confirmed_at);
  const dailyLimit = isVerifiedAccount ? 15 : 5;
  const now = new Date();
  const quotaDay = getWibDay(now);
  const resetAt = getNextWibReset(now);

  let requestJson: Record<string, unknown>;
  try {
    const rawBody = await request.text();
    if (new TextEncoder().encode(rawBody).length > maxRequestBytes) {
      return response({ code: "REQUEST_TOO_LARGE" }, 413);
    }
    const parsed: unknown = JSON.parse(rawBody);
    if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
      return response({ code: "INVALID_REQUEST" }, 400);
    }
    requestJson = parsed as Record<string, unknown>;
  } catch {
    return response({ code: "INVALID_JSON" }, 400);
  }

  const requestId = requestJson.requestId;
  const callKind = requestJson.callKind;
  const providerRequest = requestJson.request;
  if (typeof requestId !== "string" || !requestIdPattern.test(requestId)) {
    return response({ code: "INVALID_REQUEST_ID" }, 400);
  }
  if (callKind !== "primary" && callKind !== "synthesis") {
    return response({ code: "INVALID_CALL_KIND" }, 400);
  }
  if (typeof providerRequest !== "object" || providerRequest === null ||
    Array.isArray(providerRequest)) {
    return response({ code: "INVALID_GEMINI_REQUEST" }, 400);
  }
  const contents = (providerRequest as Record<string, unknown>).contents;
  if (!Array.isArray(contents) || contents.length === 0 || contents.length > 8) {
    return response({ code: "INVALID_GEMINI_CONTENTS" }, 400);
  }

  let quota: QuotaResult;
  try {
    quota = await reserveQuota({
      userId: user.id,
      day: quotaDay,
      dailyLimit,
      requestId,
      callKind,
    }, supabaseUrl, serviceRoleKey);
  } catch {
    return response({ code: "QUOTA_SERVICE_UNAVAILABLE" }, 503);
  }
  if (!quota.is_allowed) {
    return response({
      code: "PROMPT_QUOTA_EXHAUSTED",
      message: `Jatah hari ini sudah digunakan (${quota.prompts_used}/${dailyLimit}).`,
      resetAt,
      used: quota.prompts_used,
      limit: dailyLimit,
    }, 429, withQuotaHeaders(quota.prompts_used, dailyLimit, resetAt));
  }

  const keys = getKeys();
  if (keys.length === 0) {
    if (callKind === "primary") {
      await releasePrimaryQuota(user.id, quotaDay, requestId, supabaseUrl, serviceRoleKey);
    }
    return response({ code: "GEMINI_NOT_CONFIGURED" }, 503);
  }
  const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
  if (!/^gemini-[a-zA-Z0-9.-]+$/.test(model)) {
    if (callKind === "primary") {
      await releasePrimaryQuota(user.id, quotaDay, requestId, supabaseUrl, serviceRoleKey);
    }
    return response({ code: "GEMINI_MODEL_NOT_CONFIGURED" }, 503);
  }

  const boundedRequest = providerRequest as Record<string, unknown>;
  const generationConfig = boundedRequest.generationConfig;
  if (typeof generationConfig === "object" && generationConfig !== null) {
    const config = generationConfig as Record<string, unknown>;
    const requestedTokens = Number(config.maxOutputTokens ?? maxOutputTokens);
    config.maxOutputTokens = Number.isFinite(requestedTokens)
      ? Math.min(Math.max(Math.floor(requestedTokens), 64), maxOutputTokens)
      : maxOutputTokens;
  } else {
    boundedRequest.generationConfig = { maxOutputTokens };
  }

  try {
    const upstream = await callGemini(boundedRequest, keys, model);
    if (!upstream.ok) {
      const body = await upstream.text();
      return response(JSON.parse(body), upstream.status,
        withQuotaHeaders(quota.prompts_used, dailyLimit, resetAt));
    }
    const body = await upstream.text();
    return new Response(body, {
      status: 200,
      headers: {
        ...corsHeaders,
        "content-type": "application/json; charset=utf-8",
        ...withQuotaHeaders(quota.prompts_used, dailyLimit, resetAt),
      },
    });
  } catch {
    if (callKind === "primary") {
      await releasePrimaryQuota(user.id, quotaDay, requestId, supabaseUrl, serviceRoleKey);
    }
    return response({ code: "GEMINI_UNAVAILABLE", message: "Asisten sedang tidak dapat dihubungi." }, 503);
  }
});