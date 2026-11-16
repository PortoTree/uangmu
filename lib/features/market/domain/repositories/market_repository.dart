import '../models/market_asset.dart';

abstract class MarketRepository {
  Future<List<MarketAsset>> getMarketHighlights();
  Future<List<MarketAsset>> getAssetsByCategory(MarketCategory category);
  Future<List<MarketAsset>> getAllAssets();
  Future<MarketAsset?> getAssetDetail(String symbol, {MarketTimeRange range = MarketTimeRange.oneDay});
}
