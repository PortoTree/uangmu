import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/models/market_asset.dart';
import '../bloc/market_bloc.dart';
import '../bloc/market_event.dart';
import '../bloc/market_state.dart';
import 'market_sparkline.dart';

class MarketDetailBottomSheet extends StatefulWidget {
  final MarketAsset asset;

  const MarketDetailBottomSheet({
    super.key,
    required this.asset,
  });

  @override
  State<MarketDetailBottomSheet> createState() => _MarketDetailBottomSheetState();
}

class _MarketDetailBottomSheetState extends State<MarketDetailBottomSheet> {
  MarketTimeRange _selectedRange = MarketTimeRange.oneDay;

  @override
  void initState() {
    super.initState();
    // Dispatch detail load for the initial timeframe
    context.read<MarketBloc>().add(
          SelectAssetDetailEvent(widget.asset.id, range: _selectedRange),
        );
  }

  void _onTimeRangeChanged(MarketTimeRange range) {
    setState(() => _selectedRange = range);
    context.read<MarketBloc>().add(
          SelectAssetDetailEvent(widget.asset.id, range: range),
        );
  }

  String _formatPrice(MarketAsset asset) {
    if (asset.category == MarketCategory.stock) {
      return CurrencyFormatter.format(asset.currentPrice);
    } else if (asset.category == MarketCategory.gold) {
      return '${CurrencyFormatter.format(asset.currentPrice)}/gr';
    } else {
      return '${CurrencyFormatter.format(asset.currentPrice)}/${asset.id.replaceAll('=X', '')}';
    }
  }

  Widget _buildTimeframeTab(String label, MarketTimeRange range) {
    final isSelected = _selectedRange == range;
    return GestureDetector(
      onTap: () => _onTimeRangeChanged(range),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(14),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    Color? valueColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: AppColors.textSecondary),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor ?? AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketBloc, MarketState>(
      builder: (context, state) {
        // Use updated asset from detail if it matches id, otherwise fallback to widget.asset
        final asset = (state.selectedAssetDetail?.id == widget.asset.id)
            ? state.selectedAssetDetail!
            : widget.asset;

        final isPositive = asset.isPositive;
        final deltaSign = isPositive ? '+' : '';
        final changeColor = isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444);

        final List<double> chartPoints = asset.sparklinePoints.isNotEmpty
            ? asset.sparklinePoints
            : [asset.previousClose, asset.currentPrice];

        String dateFormatted;
        try {
          dateFormatted =
              DateFormat('dd MMM yyyy, HH:mm').format(asset.lastUpdated);
        } catch (_) {
          dateFormatted = 'Hari ini';
        }

        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(context).viewInsets.bottom + 28,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header: Asset Info & Category Pill
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _getCategoryColor(asset.category).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _getCategoryIcon(asset.category),
                      color: _getCategoryColor(asset.category),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              asset.id.replaceAll('.JK', '').replaceAll('=X', ''),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: _getCategoryColor(asset.category).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _getCategoryLabel(asset.category),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _getCategoryColor(asset.category),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          asset.name,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.surfaceVariant,
                      padding: const EdgeInsets.all(8),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Price & Delta badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    _formatPrice(asset),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: changeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPositive ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                          color: changeColor,
                          size: 14,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '$deltaSign${asset.changePercent.toStringAsFixed(2)}%',
                          style: TextStyle(
                            color: changeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Perubahan: $deltaSign${CurrencyFormatter.format(asset.changeAmount.abs())}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: changeColor,
                ),
              ),

              const SizedBox(height: 18),

              // Timeframe Selector Tabs
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildTimeframeTab('1 Hari', MarketTimeRange.oneDay),
                  const SizedBox(width: 8),
                  _buildTimeframeTab('1 Minggu', MarketTimeRange.oneWeek),
                  const SizedBox(width: 8),
                  _buildTimeframeTab('1 Bulan', MarketTimeRange.oneMonth),
                ],
              ),

              const SizedBox(height: 16),

              // Chart Canvas (Sparkline Large with gradient fill)
              Container(
                width: double.infinity,
                height: 130,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.4)),
                ),
                child: state.isLoadingDetail
                    ? const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (ctx, constraints) {
                          return MarketSparklineWidget(
                            dataPoints: chartPoints,
                            isPositive: isPositive,
                            width: constraints.maxWidth,
                            height: constraints.maxHeight,
                            showFill: true,
                          );
                        },
                      ),
              ),

              const SizedBox(height: 18),

              // Key Metrics Grid
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.1,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                children: [
                  _buildMetricCard(
                    title: 'Penutupan Sebelumnya',
                    value: CurrencyFormatter.format(asset.previousClose),
                    icon: Icons.history_rounded,
                  ),
                  _buildMetricCard(
                    title: 'Tertinggi (Hari Ini)',
                    value: CurrencyFormatter.format(asset.highPrice ?? asset.currentPrice),
                    icon: Icons.trending_up_rounded,
                    valueColor: const Color(0xFF10B981),
                  ),
                  _buildMetricCard(
                    title: 'Terendah (Hari Ini)',
                    value: CurrencyFormatter.format(asset.lowPrice ?? asset.currentPrice),
                    icon: Icons.trending_down_rounded,
                    valueColor: const Color(0xFFEF4444),
                  ),
                  _buildMetricCard(
                    title: asset.category == MarketCategory.gold ? 'Harga Buyback' : 'Volume Perdagangan',
                    value: asset.category == MarketCategory.gold
                        ? CurrencyFormatter.format(asset.currentPrice * 0.92)
                        : (asset.volume != null ? NumberFormat.compact().format(asset.volume) : '-'),
                    icon: asset.category == MarketCategory.gold ? Icons.monetization_on_rounded : Icons.bar_chart_rounded,
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Last update footer
              Center(
                child: Text(
                  'Diperbarui: $dateFormatted WIB',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }

  Color _getCategoryColor(MarketCategory category) {
    switch (category) {
      case MarketCategory.stock:
        return const Color(0xFF0991FC); // Sky blue
      case MarketCategory.gold:
        return const Color(0xFFF59E0B); // Amber / Gold
      case MarketCategory.forex:
        return const Color(0xFF10B981); // Emerald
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

  String _getCategoryLabel(MarketCategory category) {
    switch (category) {
      case MarketCategory.stock:
        return 'SAHAM IDX';
      case MarketCategory.gold:
        return 'LOGAM MULIA';
      case MarketCategory.forex:
        return 'KURS VALAS';
    }
  }
}
