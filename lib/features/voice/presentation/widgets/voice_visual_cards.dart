import 'package:flutter/material.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import '../../domain/models/parsed_voice_result.dart';

class AiVisualCardWidget extends StatelessWidget {
  final AiVisualCardData data;

  const AiVisualCardWidget({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    switch (data.type) {
      case AiVisualCardType.balanceSummary:
        return BalanceSummaryCard(data: data);
      case AiVisualCardType.cashflowSummary:
        return CashflowSummaryCard(data: data);
      case AiVisualCardType.categoryBreakdown:
        return CategoryBreakdownCard(data: data);
      case AiVisualCardType.savingsProgress:
        return SavingsProgressCard(data: data);
      case AiVisualCardType.transactionList:
        return TransactionListVisualCard(data: data);
    }
  }
}

class _CardShell extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;
  final Widget child;

  const _CardShell({
    required this.icon,
    required this.accent,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class BalanceSummaryCard extends StatelessWidget {
  final AiVisualCardData data;

  const BalanceSummaryCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final total = data.totalBalance ??
        data.items.fold<double>(0.0, (sum, item) => sum + item.amount);

    return _CardShell(
      icon: Icons.account_balance_wallet_rounded,
      accent: AppColors.primary,
      title: data.title.isNotEmpty ? data.title : 'Ringkasan Saldo Dompet',
      subtitle: data.subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            CurrencyFormatter.format(total),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (data.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final item in data.items.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        style: const TextStyle(fontSize: 11.5, color: Colors.black87),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        CurrencyFormatter.format(item.amount),
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class CashflowSummaryCard extends StatelessWidget {
  final AiVisualCardData data;

  const CashflowSummaryCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final income = data.totalIncome ?? 0.0;
    final expense = data.totalExpense ?? 0.0;
    final net = data.netCashflow ?? (income - expense);
    final prevExp = data.previousExpense;

    String? diffText;
    Color diffColor = Colors.grey.shade600;
    if (prevExp != null && prevExp > 0) {
      final diff = expense - prevExp;
      final pct = ((diff / prevExp) * 100).abs().toStringAsFixed(0);
      if (diff > 0) {
        diffText = 'Pengeluaran naik $pct% vs bulan lalu';
        diffColor = Colors.red.shade700;
      } else if (diff < 0) {
        diffText = 'Hemat $pct% vs bulan lalu';
        diffColor = const Color(0xFF047857);
      } else {
        diffText = 'Sama persis dengan bulan lalu';
      }
    }

    return _CardShell(
      icon: Icons.bar_chart_rounded,
      accent: const Color(0xFF0EA5E9),
      title: data.title.isNotEmpty ? data.title : 'Ringkasan Cashflow',
      subtitle: data.subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Masuk',
                  amount: income,
                  color: const Color(0xFF059669),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Keluar',
                  amount: expense,
                  color: Colors.red.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Net Cashflow',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${net >= 0 ? "+" : "-"}${CurrencyFormatter.format(net.abs())}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: net >= 0 ? const Color(0xFF047857) : Colors.red.shade700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (diffText != null) ...[
            const SizedBox(height: 6),
            Text(
              diffText,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: diffColor),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            CurrencyFormatter.format(amount),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class CategoryBreakdownCard extends StatelessWidget {
  final AiVisualCardData data;

  const CategoryBreakdownCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final total = data.totalExpense ??
        data.items.fold<double>(0.0, (sum, item) => sum + item.amount);

    return _CardShell(
      icon: Icons.pie_chart_rounded,
      accent: const Color(0xFFF59E0B),
      title: data.title.isNotEmpty ? data.title : 'Breakdown Kategori',
      subtitle: data.subtitle,
      child: data.items.isEmpty
          ? const Text(
              'Belum ada data kategori di periode ini.',
              style: TextStyle(fontSize: 11.5, color: Colors.black54),
            )
          : Column(
              children: data.items.take(5).map((item) {
                final pct = item.percentage ??
                    (total > 0 ? (item.amount / total) * 100 : 0.0);
                final progress = (pct / 100).clamp(0.0, 1.0);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${CurrencyFormatter.format(item.amount)} (${pct.toStringAsFixed(0)}%)',
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.grey.shade200,
                          color: const Color(0xFFF59E0B),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class SavingsProgressCard extends StatelessWidget {
  final AiVisualCardData data;

  const SavingsProgressCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      icon: Icons.savings_rounded,
      accent: const Color(0xFF10B981),
      title: data.title.isNotEmpty ? data.title : 'Progres Target Tabungan',
      subtitle: data.subtitle,
      child: data.items.isEmpty
          ? const Text(
              'Belum ada dompet tabungan yang terdaftar.',
              style: TextStyle(fontSize: 11.5, color: Colors.black54),
            )
          : Column(
              children: data.items.map((item) {
                final target = item.secondaryAmount ?? 0.0;
                final progress = target > 0 ? (item.amount / target).clamp(0.0, 1.0) : 0.0;
                final remaining = target > item.amount ? target - item.amount : 0.0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${(progress * 100).toStringAsFixed(0)}%',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF047857),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.grey.shade200,
                          color: const Color(0xFF10B981),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        target > 0
                            ? '${CurrencyFormatter.format(item.amount)} / ${CurrencyFormatter.format(target)} (kurang ${CurrencyFormatter.format(remaining)})'
                            : CurrencyFormatter.format(item.amount),
                        style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class TransactionListVisualCard extends StatelessWidget {
  final AiVisualCardData data;

  const TransactionListVisualCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      icon: Icons.receipt_long_rounded,
      accent: AppColors.primary,
      title: data.title.isNotEmpty ? data.title : 'Daftar Transaksi',
      subtitle: data.subtitle,
      child: data.items.isEmpty
          ? const Text(
              'Tidak ada transaksi yang cocok.',
              style: TextStyle(fontSize: 11.5, color: Colors.black54),
            )
          : Column(
              children: data.items.take(6).map((item) {
                final isInc = item.type == 'income';
                final isTrf = item.type == 'transfer';
                final color = isTrf
                    ? AppColors.primary
                    : (isInc ? const Color(0xFF059669) : Colors.red.shade600);
                final prefix = isTrf ? '⇄ ' : (isInc ? '+' : '-');

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (item.subtitle != null && item.subtitle!.isNotEmpty)
                              Text(
                                item.subtitle!,
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '$prefix${CurrencyFormatter.format(item.amount)}',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class TransferConfirmationCard extends StatelessWidget {
  final ParsedTransferItem transfer;
  final String sourceName;
  final String targetName;
  final bool isSaved;
  final bool isCancelled;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const TransferConfirmationCard({
    super.key,
    required this.transfer,
    required this.sourceName,
    required this.targetName,
    required this.isSaved,
    required this.isCancelled,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Swap/Pindah',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  CurrencyFormatter.format(transfer.amount),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  sourceName,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.primary),
              ),
              Expanded(
                child: Text(
                  targetName,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (transfer.notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              transfer.notes,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          if (isSaved)
            const _StatusBadge(
              label: 'Swap/Pindah Tersimpan ✓',
              bgColor: Color(0xFFECFDF5),
              borderColor: Color(0xFFA7F3D0),
              textColor: Color(0xFF047857),
              icon: Icons.verified_rounded,
            )
          else if (isCancelled)
            _StatusBadge(
              label: 'Swap/Pindah Dibatalkan',
              bgColor: Colors.grey.shade100,
              borderColor: Colors.grey.shade300,
              textColor: Colors.grey.shade700,
              icon: Icons.close_rounded,
            )
          else
            _ConfirmCancelButtons(
              confirmLabel: 'Konfirmasi Swap/Pindah',
              confirmIcon: Icons.swap_horiz_rounded,
              confirmColor: AppColors.primary,
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

class MutationConfirmationCard extends StatelessWidget {
  final ParsedTransactionMutation mutation;
  final bool isSaved;
  final bool isCancelled;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const MutationConfirmationCard({
    super.key,
    required this.mutation,
    required this.isSaved,
    required this.isCancelled,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isDelete = mutation.isDelete;
    final hasTarget = mutation.targetTransactionId != null && mutation.targetTransactionId!.isNotEmpty;
    final accentColor = isDelete ? Colors.redAccent : const Color(0xFFF59E0B);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDelete ? Icons.delete_outline_rounded : Icons.edit_note_rounded,
                size: 16,
                color: accentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isDelete ? 'Konfirmasi Hapus Transaksi' : 'Konfirmasi Ubah Transaksi',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            mutation.targetSummary,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.black87),
          ),
          if (mutation.originalAmount != null) ...[
            const SizedBox(height: 2),
            Text(
              'Saat ini: ${CurrencyFormatter.format(mutation.originalAmount!)}'
              '${mutation.originalNotes?.isNotEmpty == true ? ' • ${mutation.originalNotes}' : ''}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
          if (!isDelete) ...[
            const SizedBox(height: 4),
            if (mutation.newAmount != null)
              Text(
                'Nominal baru: ${CurrencyFormatter.format(mutation.newAmount!)}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF047857),
                ),
              ),
            if (mutation.newNotes != null)
              Text(
                'Catatan baru: ${mutation.newNotes}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black87),
              ),
            if (mutation.newCategoryHint != null && mutation.newCategoryHint!.isNotEmpty)
              Text(
                'Kategori baru: ${mutation.newCategoryHint}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black87),
              ),
            if (mutation.newWalletHint != null && mutation.newWalletHint!.isNotEmpty)
              Text(
                'Dompet baru: ${mutation.newWalletHint}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black87),
              ),
            if (mutation.newDate != null)
              Text(
                'Tanggal baru: ${mutation.newDate!.day.toString().padLeft(2, "0")}/${mutation.newDate!.month.toString().padLeft(2, "0")}/${mutation.newDate!.year}',
                style: const TextStyle(fontSize: 11.5, color: Colors.black87),
              ),
          ],
          const SizedBox(height: 10),
          if (!hasTarget)
            const _StatusBadge(
              label: 'Transaksi target tidak ditemukan di riwayat terakhir',
              bgColor: Color(0xFFFEF2F2),
              borderColor: Color(0xFFFECACA),
              textColor: Color(0xFFB91C1C),
              icon: Icons.info_outline_rounded,
            )
          else if (isSaved)
            _StatusBadge(
              label: isDelete ? 'Transaksi Dihapus ✓' : 'Perubahan Diterapkan ✓',
              bgColor: const Color(0xFFECFDF5),
              borderColor: const Color(0xFFA7F3D0),
              textColor: const Color(0xFF047857),
              icon: Icons.verified_rounded,
            )
          else if (isCancelled)
            _StatusBadge(
              label: 'Aksi Dibatalkan',
              bgColor: Colors.grey.shade100,
              borderColor: Colors.grey.shade300,
              textColor: Colors.grey.shade700,
              icon: Icons.close_rounded,
            )
          else
            _ConfirmCancelButtons(
              confirmLabel: isDelete ? 'Hapus Transaksi' : 'Terapkan',
              confirmIcon: isDelete ? Icons.delete_rounded : Icons.check_rounded,
              confirmColor: isDelete ? Colors.redAccent : const Color(0xFF10B981),
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

class ReminderConfirmationCard extends StatelessWidget {
  final ParsedReminderDraft reminder;
  final bool isSaved;
  final bool isCancelled;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const ReminderConfirmationCard({
    super.key,
    required this.reminder,
    required this.isSaved,
    required this.isCancelled,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final String typeLabel = switch (reminder.reminderType) {
      'spending_limit' => 'Batas Pengeluaran',
      'low_balance' => 'Saldo Menipis',
      _ => 'Jadwal & Tagihan',
    };
    final String freqLabel = switch (reminder.frequency) {
      'daily' => 'Harian',
      'weekly' => 'Mingguan',
      _ => 'Bulanan',
    };
    final String targetHint = reminder.resolvedCategoryName ??
        reminder.categoryHint ??
        reminder.resolvedWalletName ??
        reminder.walletHint ??
        '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.alarm_add_rounded, size: 16, color: Color(0xFFD97706)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  typeLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reminder.title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.black87),
          ),
          if (reminder.amount > 0) ...[
            const SizedBox(height: 2),
            Text(
              'Nominal: ${CurrencyFormatter.format(reminder.amount)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            reminder.reminderType == 'low_balance'
                ? (targetHint.isNotEmpty ? 'Dompet: $targetHint' : 'Semua Dompet Aktif')
                : 'Periode: $freqLabel${targetHint.isNotEmpty ? " • $targetHint" : ""}',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          if (isSaved)
            const _StatusBadge(
              label: 'Pengingat Aktif ✓',
              bgColor: Color(0xFFECFDF5),
              borderColor: Color(0xFFA7F3D0),
              textColor: Color(0xFF047857),
              icon: Icons.verified_rounded,
            )
          else if (isCancelled)
            _StatusBadge(
              label: 'Pengingat Dibatalkan',
              bgColor: Colors.grey.shade100,
              borderColor: Colors.grey.shade300,
              textColor: Colors.grey.shade700,
              icon: Icons.close_rounded,
            )
          else
            _ConfirmCancelButtons(
              confirmLabel: 'Aktifkan Pengingat',
              confirmIcon: Icons.alarm_on_rounded,
              confirmColor: const Color(0xFF10B981),
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

class WalletActionConfirmationCard extends StatelessWidget {
  final ParsedWalletAction action;
  final bool isSaved;
  final bool isCancelled;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const WalletActionConfirmationCard({
    super.key,
    required this.action,
    required this.isSaved,
    required this.isCancelled,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isDelete = action.action == 'delete';
    final title = switch (action.action) {
      'create' => 'Konfirmasi Tambah Dompet',
      'edit' => 'Konfirmasi Ubah Dompet',
      _ => 'Konfirmasi Hapus Dompet',
    };
    final confirmLabel = switch (action.action) {
      'create' => 'Tambah Dompet',
      'edit' => 'Simpan Perubahan',
      _ => 'Hapus Dompet',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Text(
            action.name ?? action.resolvedWalletName ?? action.walletHint ?? 'Dompet',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            'Tipe: ${action.type ?? '-'}'
            '${action.balance != null ? ' · Saldo: ${CurrencyFormatter.format(action.balance!)}' : ''}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 10),
          if (isCancelled)
            _StatusBadge(
              label: 'Aksi Dibatalkan',
              bgColor: Colors.grey.shade100,
              borderColor: Colors.grey.shade300,
              textColor: Colors.grey.shade700,
              icon: Icons.close_rounded,
            )
          else if (isSaved)
            _StatusBadge(
              label: 'Sudah Diterapkan ✓',
              bgColor: const Color(0xFFECFDF5),
              borderColor: const Color(0xFFA7F3D0),
              textColor: const Color(0xFF047857),
              icon: Icons.verified_rounded,
            )
          else
            _ConfirmCancelButtons(
              confirmLabel: confirmLabel,
              confirmIcon: isDelete ? Icons.delete_rounded : Icons.check_rounded,
              confirmColor: isDelete ? Colors.redAccent : const Color(0xFF10B981),
              onConfirm: onConfirm,
              onCancel: onCancel,
            ),
        ],
      ),
    );
  }
}

class _ConfirmCancelButtons extends StatelessWidget {
  final String confirmLabel;
  final IconData confirmIcon;
  final Color confirmColor;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _ConfirmCancelButtons({
    required this.confirmLabel,
    required this.confirmIcon,
    required this.confirmColor,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: onConfirm,
          icon: Icon(confirmIcon, size: 16),
          label: Text(
            confirmLabel,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton(
          onPressed: onCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.grey.shade700,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('Batal', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final IconData icon;

  const _StatusBadge({
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: textColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 11.5),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
