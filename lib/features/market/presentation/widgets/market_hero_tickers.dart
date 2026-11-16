import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../domain/models/market_asset.dart';
import '../bloc/market_bloc.dart';
import 'market_detail_bottom_sheet.dart';

class MarketHeroTickers extends StatelessWidget {
  final List<MarketAsset> highlights;

  const MarketHeroTickers({
    super.key,
    required this.highlights,
  });

  void _openDetail(BuildContext context, MarketAsset asset) {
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

  String _formatValue(MarketAsset asset) {
    if (asset.id == '^JKSE') {
      return asset.currentPrice.toStringAsFixed(2);
    } else if (asset.category == MarketCategory.gold) {
      return CurrencyFormatter.format(asset.currentPrice);
    } else {
      return CurrencyFormatter.format(asset.currentPrice);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (highlights.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 122,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: highlights.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final asset = highlights[index];
          final isPositive = asset.isPositive;
          final changeColor = isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444);
          final deltaSign = isPositive ? '+' : '';

          Color accentColor;
          IconData icon;
          if (asset.category == MarketCategory.gold) {
            accentColor = const Color(0xFFF59E0B);
            icon = Icons.workspace_premium_rounded;
          } else if (asset.category == MarketCategory.forex) {
            accentColor = const Color(0xFF10B981);
            icon = Icons.currency_exchange_rounded;
          } else {
            accentColor = const Color(0xFF0991FC);
            icon = Icons.insights_rounded;
          }

          return Container(
            width: 175,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openDetail(context, asset),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, size: 16, color: accentColor),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              asset.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _formatValue(asset),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        children: [
                          Icon(
                            isPositive ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                            size: 13,
                            color: changeColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '$deltaSign${asset.changePercent.toStringAsFixed(2)}%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: changeColor,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            asset.id == '^JKSE' ? 'Poin' : (asset.category == MarketCategory.gold ? '/gr' : ''),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w500,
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
        },
      ),
    );
  }
}
