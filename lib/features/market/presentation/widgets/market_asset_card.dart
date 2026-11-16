import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../domain/models/market_asset.dart';
import '../bloc/market_bloc.dart';
import 'market_detail_bottom_sheet.dart';
import 'market_sparkline.dart';

class MarketAssetCard extends StatelessWidget {
  final MarketAsset asset;

  const MarketAssetCard({
    super.key,
    required this.asset,
  });

  void _openDetail(BuildContext context) {
    final bloc = context.read<MarketBloc>();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: MarketDetailBottomSheet(asset: asset),
      ),
    );
  }

  String _formatPrice(MarketAsset asset) {
    if (asset.category == MarketCategory.stock) {
      return CurrencyFormatter.format(asset.currentPrice);
    } else if (asset.category == MarketCategory.gold) {
      return CurrencyFormatter.format(asset.currentPrice);
    } else {
      return CurrencyFormatter.format(asset.currentPrice);
    }
  }

  Color _getCategoryColor(MarketCategory category) {
    switch (category) {
      case MarketCategory.stock:
        return const Color(0xFF0991FC);
      case MarketCategory.gold:
        return const Color(0xFFF59E0B);
      case MarketCategory.forex:
        return const Color(0xFF10B981);
    }
  }

  IconData _getCategoryIcon(MarketCategory category) {
    switch (category) {
      case MarketCategory.stock:
        return Icons.show_chart_rounded;
      case MarketCategory.gold:
        return Icons.workspace_premium_rounded;
      case MarketCategory.forex:
        return Icons.currency_exchange_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPositive = asset.isPositive;
    final changeColor = isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final deltaSign = isPositive ? '+' : '';
    final categoryColor = _getCategoryColor(asset.category);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openDetail(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Icon Avatar
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: categoryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _getCategoryIcon(asset.category),
                    color: categoryColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),

                // Name & Symbol
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.id.replaceAll('.JK', '').replaceAll('=X', ''),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        asset.name,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Sparkline
                MarketSparklineWidget(
                  dataPoints: asset.sparklinePoints,
                  isPositive: isPositive,
                  width: 54,
                  height: 26,
                  showFill: false,
                ),
                const SizedBox(width: 14),

                // Price & Percentage Badge
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatPrice(asset),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: changeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPositive ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                            color: changeColor,
                            size: 16,
                          ),
                          Text(
                            '$deltaSign${asset.changePercent.toStringAsFixed(2)}%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: changeColor,
                            ),
                          ),
                        ],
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
