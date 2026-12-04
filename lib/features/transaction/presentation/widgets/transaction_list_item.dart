import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/transaction_model.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/theme/app_colors.dart';

class TransactionListItem extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;

  const TransactionListItem({
    super.key,
    required this.transaction,
    this.onDelete,
    this.onTap,
  });

  IconData _getCategoryIcon(String? iconName) {
    switch (iconName) {
      case 'fastfood_rounded':
      case 'food':
        return Icons.fastfood_rounded;
      case 'directions_car_rounded':
      case 'transport':
        return Icons.directions_car_rounded;
      case 'shopping_bag_rounded':
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'receipt_rounded':
      case 'bill':
        return Icons.receipt_rounded;
      case 'movie_rounded':
      case 'entertainment':
        return Icons.movie_rounded;
      case 'medical_services_rounded':
      case 'health':
        return Icons.medical_services_rounded;
      case 'payments_rounded':
      case 'salary':
        return Icons.payments_rounded;
      case 'redeem_rounded':
        return Icons.redeem_rounded;
      case 'trending_up_rounded':
      case 'investment':
        return Icons.trending_up_rounded;
      case 'category_rounded':
      default:
        return Icons.category_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTransfer = transaction.isTransfer;
    final isExpense = transaction.isExpense;
    final color = isTransfer
        ? AppColors.primary
        : (isExpense ? AppColors.danger : AppColors.success);
    final sign = isTransfer ? '⇄ ' : (isExpense ? '-' : '+');
    String dateFormatted;
    try {
      dateFormatted = DateFormat('dd MMM, HH:mm', 'id_ID').format(transaction.transactionDate);
    } catch (_) {
      dateFormatted = DateFormat('dd MMM, HH:mm').format(transaction.transactionDate);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          splashColor: color.withValues(alpha: 0.08),
          highlightColor: color.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Category / Swap Icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isTransfer
                        ? Icons.swap_horiz_rounded
                        : _getCategoryIcon(transaction.category?.icon),
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),

                // Title & Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.notes?.isNotEmpty == true
                            ? transaction.notes!
                            : (isTransfer
                                ? 'Swap/Pindah Saldo'
                                : (transaction.category?.name ??
                                    (isExpense ? 'Pengeluaran' : 'Pemasukan'))),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Builder(
                        builder: (context) {
                          final subtitleParts = <String>[];
                          if (isTransfer) {
                            subtitleParts.add('Swap/Pindah');
                            final sourceName = transaction.wallet?.name ?? 'Dompet';
                            final targetName = transaction.targetWallet?.name ?? 'Tujuan';
                            subtitleParts.add('$sourceName → $targetName');
                          } else {
                            if (transaction.notes?.isNotEmpty == true && transaction.category != null) {
                              subtitleParts.add(transaction.category!.name);
                            }
                            if (transaction.wallet != null) {
                              subtitleParts.add(transaction.wallet!.name);
                            }
                          }
                          subtitleParts.add(dateFormatted);

                          return Text(
                            subtitleParts.join(' • '),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Amount & Delete action
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$sign${CurrencyFormatter.format(transaction.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: color,
                      ),
                    ),
                    if (onDelete != null)
                      GestureDetector(
                        onTap: onDelete,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.textMuted),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
