import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/models/market_asset.dart';
import '../bloc/market_bloc.dart';
import '../bloc/market_event.dart';
import '../bloc/market_state.dart';
import '../widgets/market_asset_card.dart';
import '../widgets/market_hero_tickers.dart';

class MarketMonitorScreen extends StatefulWidget {
  final bool isEmbedded;

  const MarketMonitorScreen({
    super.key,
    this.isEmbedded = false,
  });

  @override
  State<MarketMonitorScreen> createState() => _MarketMonitorScreenState();
}

class _MarketMonitorScreenState extends State<MarketMonitorScreen> {
  @override
  void initState() {
    super.initState();
    final bloc = context.read<MarketBloc>();
    if (bloc.state.assets.isEmpty && !bloc.state.isLoading) {
      bloc.add(const LoadMarketEvent());
    }
  }

  Widget _buildCategoryChip({
    required String label,
    required MarketCategory? category,
    required MarketCategory? selectedCategory,
    IconData? icon,
  }) {
    final isSelected = category == selectedCategory;
    return GestureDetector(
      onTap: () {
        context.read<MarketBloc>().add(FilterMarketCategoryEvent(category));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border.withValues(alpha: 0.6),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, MarketState state) {
    if (state.isLoading && state.assets.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 16),
            Text(
              'Menghubungkan ke Bursa Pasar...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (state.errorMessage != null && state.assets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 54, color: AppColors.textMuted),
              const SizedBox(height: 14),
              const Text(
                'Gagal Memuat Data Pasar',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Periksa koneksi internet Anda lalu coba lagi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () {
                  context.read<MarketBloc>().add(const LoadMarketEvent());
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final filteredAssets = state.filteredAssets;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        context.read<MarketBloc>().add(const RefreshMarketEvent());
        // Wait briefly for smooth pull feedback
        await Future.delayed(const Duration(milliseconds: 600));
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          // Live status badge
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Harga Pasar Realtime',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF10B981),
                ),
              ),
              const Spacer(),
              const Text(
                'IDX • Logam Mulia • BI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Hero Benchmark Tickers
          MarketHeroTickers(highlights: state.highlights),

          const SizedBox(height: 20),

          // Category Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildCategoryChip(
                  label: 'Semua',
                  category: null,
                  selectedCategory: state.selectedCategory,
                  icon: Icons.grid_view_rounded,
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  label: 'Saham IDX',
                  category: MarketCategory.stock,
                  selectedCategory: state.selectedCategory,
                  icon: Icons.show_chart_rounded,
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  label: 'Emas Antam',
                  category: MarketCategory.gold,
                  selectedCategory: state.selectedCategory,
                  icon: Icons.workspace_premium_rounded,
                ),
                const SizedBox(width: 8),
                _buildCategoryChip(
                  label: 'Kurs Valas',
                  category: MarketCategory.forex,
                  selectedCategory: state.selectedCategory,
                  icon: Icons.currency_exchange_rounded,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Asset items list
          if (filteredAssets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Tidak ada data aset untuk kategori ini',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredAssets.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                return MarketAssetCard(asset: filteredAssets[index]);
              },
            ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocBuilder<MarketBloc, MarketState>(
      builder: (context, state) {
        return _buildBody(context, state);
      },
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pasar Finansial Realtime',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
            onPressed: () {
              context.read<MarketBloc>().add(const RefreshMarketEvent());
            },
          ),
        ],
      ),
      body: content,
    );
  }
}
