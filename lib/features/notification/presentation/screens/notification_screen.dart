import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class NotificationItem {
  final String title;
  final String message;
  final String time;
  final IconData icon;
  final bool isUnread;

  NotificationItem({
    required this.title,
    required this.message,
    required this.time,
    required this.icon,
    this.isUnread = false,
  });
}

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notifications = [
      NotificationItem(
        title: 'Pengingat Catat Finansial',
        message: 'Sudah catat pengeluaran hari ini? Ketuk tombol (+) untuk mencatat dengan suara atau manual.',
        time: 'Baru saja',
        icon: Icons.notifications_active_rounded,
        isUnread: true,
      ),
      NotificationItem(
        title: 'Status Keuangan Stabil',
        message: 'Pengeluaran mingguan Anda masih dalam batas aman anggaran bulanan.',
        time: 'Kemarin, 19:30',
        icon: Icons.check_circle_rounded,
      ),
      NotificationItem(
        title: 'Fitur Baru: Asisten Suara +UangMu',
        message: 'Sekarang kamu bisa mencatat transaksi hanya dengan mengucapkan kalimat alami!',
        time: '3 hari yang lalu',
        icon: Icons.auto_awesome_rounded,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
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
      ),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        itemCount: notifications.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = notifications[index];
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: item.isUnread
                    ? AppColors.primary.withValues(alpha: 0.4)
                    : AppColors.border.withValues(alpha: 0.6),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: item.isUnread
                        ? AppColors.primaryLight
                        : AppColors.surfaceVariant,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item.icon,
                    color: item.isUnread ? AppColors.primaryDark : AppColors.textSecondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: item.isUnread ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Text(
                            item.time,
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.message,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
