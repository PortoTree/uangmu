import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/services/app_notification_storage.dart';

class NotificationScreen extends StatefulWidget {
  final bool showAppBar;
  final AppNotificationStorage storage;

  const NotificationScreen({
    super.key,
    this.showAppBar = true,
    this.storage = const AppNotificationStorage(),
  });

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<AppNotificationItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    AppNotificationStorage.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppNotificationStorage.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await widget.storage.loadNotifications();
    if (!mounted) return;
    setState(() {
      _items = loaded;
      _isLoading = false;
    });
  }

  Future<void> _markRead(int index) async {
    final item = _items[index];
    if (item.isRead) return;
    await widget.storage.markAsRead(item.id);
    if (!mounted) return;
    setState(() {
      _items[index] = item.copyWith(isRead: true);
    });
  }

  Future<void> _clearAll() async {
    await widget.storage.clearAll();
    if (!mounted) return;
    setState(() => _items = []);
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m • $hh.$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: widget.showAppBar
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: const Text(
                'Pemberitahuan',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              centerTitle: true,
              actions: [
                if (_items.isNotEmpty)
                  TextButton(
                    onPressed: _clearAll,
                    child: const Text('Bersihkan'),
                  ),
              ],
            )
          : null,
      body: Padding(
        padding: EdgeInsets.fromLTRB(20, widget.showAppBar ? 12 : 8, 20, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.showAppBar) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pemberitahuan',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (_items.isNotEmpty)
                    TextButton(
                      onPressed: _clearAll,
                      child: const Text('Bersihkan', style: TextStyle(fontSize: 12.5)),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                      ? Center(
                          child: Container(
                            key: const ValueKey('notifications_empty_state'),
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  size: 52,
                                  color: Colors.grey.shade300,
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Belum Ada Pemberitahuan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Semua pemberitahuan pengingat tagihan akan muncul di sini.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade500,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return GestureDetector(
                                onTap: () => _markRead(index),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: !item.isRead
                                          ? AppColors.primary.withValues(alpha: 0.4)
                                          : AppColors.border.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: !item.isRead
                                              ? AppColors.primaryLight
                                              : AppColors.surfaceVariant,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.alarm_rounded,
                                          color: !item.isRead
                                              ? AppColors.primaryDark
                                              : AppColors.textSecondary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.title,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                      color: !item.isRead
                                                          ? AppColors.textPrimary
                                                          : AppColors.textSecondary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  _formatDateTime(item.createdAt),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.message,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: Colors.grey.shade700,
                                                height: 1.35,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
