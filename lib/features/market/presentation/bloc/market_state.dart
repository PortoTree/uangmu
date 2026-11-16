import 'package:equatable/equatable.dart';
import '../../domain/models/market_asset.dart';

class MarketState extends Equatable {
  final bool isLoading;
  final bool isLoadingDetail;
  final List<MarketAsset> highlights;
  final List<MarketAsset> assets;
  final MarketCategory? selectedCategory;
  final MarketAsset? selectedAssetDetail;
  final DateTime? lastUpdated;
  final String? errorMessage;

  const MarketState({
    this.isLoading = false,
    this.isLoadingDetail = false,
    this.highlights = const [],
    this.assets = const [],
    this.selectedCategory,
    this.selectedAssetDetail,
    this.lastUpdated,
    this.errorMessage,
  });

  List<MarketAsset> get filteredAssets {
    if (selectedCategory == null) return assets;
    return assets.where((a) => a.category == selectedCategory).toList();
  }

  MarketState copyWith({
    bool? isLoading,
    bool? isLoadingDetail,
    List<MarketAsset>? highlights,
    List<MarketAsset>? assets,
    MarketCategory? selectedCategory,
    bool clearSelectedCategory = false,
    MarketAsset? selectedAssetDetail,
    bool clearSelectedAssetDetail = false,
    DateTime? lastUpdated,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return MarketState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      highlights: highlights ?? this.highlights,
      assets: assets ?? this.assets,
      selectedCategory: clearSelectedCategory
          ? null
          : (selectedCategory ?? this.selectedCategory),
      selectedAssetDetail: clearSelectedAssetDetail
          ? null
          : (selectedAssetDetail ?? this.selectedAssetDetail),
      lastUpdated: lastUpdated ?? this.lastUpdated,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isLoadingDetail,
        highlights,
        assets,
        selectedCategory,
        selectedAssetDetail,
        lastUpdated,
        errorMessage,
      ];
}
