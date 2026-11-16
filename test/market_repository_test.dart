import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/market/data/datasources/market_remote_data_source.dart';
import 'package:uangmu/features/market/data/repositories/market_repository_impl.dart';

class FakeMarketRemoteDataSource implements MarketRemoteDataSource {
  bool shouldThrow = false;

  @override
  Future<MarketAsset> fetchYahooQuote({
    required String symbol,
    required String name,
    required MarketCategory category,
    String range = '1d',
    String interval = '5m',
  }) async {
    if (shouldThrow) throw Exception('Network error');
    return MarketAsset(
      id: symbol,
      name: name,
      category: category,
      currentPrice: 10000.0,
      previousClose: 9900.0,
      changeAmount: 100.0,
      changePercent: 1.01,
      lastUpdated: DateTime.now(),
      sparklinePoints: [9900.0, 9950.0, 10000.0],
    );
  }

  @override
  Future<MarketAsset> fetchAntamGoldPrice() async {
    if (shouldThrow) throw Exception('Gold network error');
    return MarketAsset(
      id: 'ANTAM_GOLD',
      name: 'Emas Antam (1 gr)',
      category: MarketCategory.gold,
      currentPrice: 1495000.0,
      previousClose: 1490000.0,
      changeAmount: 5000.0,
      changePercent: 0.34,
      lastUpdated: DateTime.now(),
      sparklinePoints: [1490000.0, 1495000.0],
      additionalDetails: {'buybackPrice': 1342000.0},
    );
  }

  @override
  Future<MarketAsset> fetchFrankfurterRate({required String from, String to = 'IDR'}) async {
    if (shouldThrow) throw Exception('Forex network error');
    return MarketAsset(
      id: '$from$to',
      name: from,
      category: MarketCategory.forex,
      currentPrice: 15800.0,
      previousClose: 15800.0,
      changeAmount: 0.0,
      changePercent: 0.0,
      lastUpdated: DateTime.now(),
    );
  }
}

void main() {
  group('MarketRepository Tests', () {
    late FakeMarketRemoteDataSource fakeDataSource;
    late MarketRepository repository;

    setUp(() {
      fakeDataSource = FakeMarketRemoteDataSource();
      repository = MarketRepositoryImpl(remoteDataSource: fakeDataSource);
    });

    test('getMarketHighlights should return exactly 3 top assets: IHSG, Gold, and USD/IDR', () async {
      final highlights = await repository.getMarketHighlights();
      expect(highlights.length, equals(3));
      expect(highlights.any((a) => a.id == '^JKSE'), isTrue);
      expect(highlights.any((a) => a.id == 'ANTAM_GOLD'), isTrue);
      expect(highlights.any((a) => a.id == 'USDIDR=X'), isTrue);
    });

    test('getAssetsByCategory should filter assets by stock, gold, and forex', () async {
      final stocks = await repository.getAssetsByCategory(MarketCategory.stock);
      expect(stocks.isNotEmpty, isTrue);
      expect(stocks.every((a) => a.category == MarketCategory.stock), isTrue);

      final gold = await repository.getAssetsByCategory(MarketCategory.gold);
      expect(gold.isNotEmpty, isTrue);
      expect(gold.every((a) => a.category == MarketCategory.gold), isTrue);

      final forex = await repository.getAssetsByCategory(MarketCategory.forex);
      expect(forex.isNotEmpty, isTrue);
      expect(forex.every((a) => a.category == MarketCategory.forex), isTrue);
    });

    test('should fallback to cached data when remote call throws an exception', () async {
      // First populate cache
      await repository.getMarketHighlights();

      // Now simulate network failure
      fakeDataSource.shouldThrow = true;
      final cachedHighlights = await repository.getMarketHighlights();
      expect(cachedHighlights.isNotEmpty, isTrue);
      expect(cachedHighlights.any((a) => a.id == 'ANTAM_GOLD'), isTrue);
    });
  });
}
