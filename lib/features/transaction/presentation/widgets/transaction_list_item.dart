import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/transaction_model.dart';
import '../../../../core/utils/currency_formatter.dart';

class TransactionListItem extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback? onDelete;

  const TransactionListItem({
    super.key,
    required this.transaction,
    this.onDelete,
  });

  IconData _getCategoryIcon(String? iconName) {
    switch (iconName) {
      case 'fastfood_rounded':
        return Icons.fastfood_rounded;
      case 'directions_car_rounded':
        return Icons.directions_car_rounded;
      case 'shopping_bag_rounded':
        return Icons.shopping_bag_rounded;
      case 'receipt_rounded':
        return Icons.receipt_rounded;
      case 'movie_rounded':
        return Icons.movie_rounded;
      case 'medical_services_rounded':
        return Icons.medical_services_rounded;
      case 'payments_rounded':
        return Icons.payments_rounded;
      case 'redeem_rounded':
        return Icons.redeem_rounded;
      case 'trending_up_rounded':
        return Icons.trending_up_rounded;
      case 'category_rounded':
      default:
        return Icons.category_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExpense = transaction.isExpense;
    final color = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final sign = isExpense ? '-' : '+';
    final dateFormatted = DateFormat('dd MMM, HH:mm', 'id_ID').format(transaction.transactionDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Category Icon
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _getCategoryIcon(transaction.category?.icon),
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
                      : (transaction.category?.name ?? (isExpense ? 'Pengeluaran' : 'Pemasukan')),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      transaction.category?.name ?? 'Lainnya',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                    const SizedBox(width: 6),
                    Text('•', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                    const SizedBox(width: 6),
                    Text(
                      transaction.wallet?.name ?? 'Dompet',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('•', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                    const SizedBox(width: 6),
                    Text(
                      dateFormatted,
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ],
            ),
          ),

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
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(Icons.delete_outline_rounded, size: 16, color: Colors.grey.shade400),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

