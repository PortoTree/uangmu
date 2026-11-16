import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/market/presentation/bloc/market_bloc.dart';
import 'package:uangmu/features/market/presentation/bloc/market_event.dart';
import 'package:uangmu/features/market/presentation/bloc/market_state.dart';

class MockMarketRepository implements MarketRepository {
  final List<MarketAsset> mockHighlights = [
    MarketAsset(
      id: '^JKSE',
      name: 'IHSG',
      category: MarketCategory.stock,
      currentPrice: 7180.0,
      previousClose: 7150.0,
      changeAmount: 30.0,
      changePercent: 0.42,
      lastUpdated: DateTime(2026, 11, 16),
    ),
    MarketAsset(
      id: 'ANTAM_GOLD',
      name: 'Emas Antam',
      category: MarketCategory.gold,
      currentPrice: 1495000.0,
      previousClose: 1490000.0,
      changeAmount: 5000.0,
      changePercent: 0.34,
      lastUpdated: DateTime(2026, 11, 16),
    ),
  ];

  final List<MarketAsset> mockStocks = [
    MarketAsset(
      id: 'BBCA.JK',
      name: 'Bank Central Asia',
      category: MarketCategory.stock,
      currentPrice: 10250.0,
      previousClose: 10100.0,
      changeAmount: 150.0,
      changePercent: 1.48,
      lastUpdated: DateTime(2026, 11, 16),
    ),
  ];

  @override
  Future<List<MarketAsset>> getMarketHighlights() async => mockHighlights;

  @override
  Future<List<MarketAsset>> getAssetsByCategory(MarketCategory category) async {
    if (category == MarketCategory.stock) return mockStocks;
    return [];
  }

  @override
  Future<List<MarketAsset>> getAllAssets() async {
    return [...mockHighlights, ...mockStocks];
  }

  @override
  Future<MarketAsset?> getAssetDetail(String symbol, {MarketTimeRange range = MarketTimeRange.oneDay}) async {
    final all = await getAllAssets();
    try {
      return all.firstWhere((a) => a.id == symbol);
    } catch (_) {
      return null;
    }
  }
}

void main() {
  group('MarketBloc Tests', () {
    late MockMarketRepository mockRepository;
    late MarketBloc marketBloc;

    setUp(() {
      mockRepository = MockMarketRepository();
      marketBloc = MarketBloc(repository: mockRepository);
    });

    tearDown(() {
      marketBloc.close();
    });

    test('initial state has empty assets and not loading', () {
      expect(marketBloc.state.isLoading, isFalse);
      expect(marketBloc.state.assets, isEmpty);
      expect(marketBloc.state.highlights, isEmpty);
    });

    test('LoadMarketEvent loads highlights and all assets successfully', () async {
      marketBloc.add(const LoadMarketEvent());

      await expectLater(
        marketBloc.stream,
        emitsInOrder([
          isA<MarketState>().having((s) => s.isLoading, 'isLoading', isTrue),
          isA<MarketState>()
              .having((s) => s.isLoading, 'isLoading', isFalse)
              .having((s) => s.highlights.length, 'highlights', equals(2))
              .having((s) => s.assets.length, 'assets', equals(3)),
        ]),
      );
    });

    test('FilterMarketCategoryEvent filters assets by selected category', () async {
      marketBloc.add(const LoadMarketEvent());
      await marketBloc.stream.firstWhere((s) => !s.isLoading && s.assets.isNotEmpty);

      marketBloc.add(const FilterMarketCategoryEvent(MarketCategory.stock));

      await expectLater(
        marketBloc.stream,
        emits(
          isA<MarketState>()
              .having((s) => s.selectedCategory, 'selectedCategory', equals(MarketCategory.stock))
              .having((s) => s.filteredAssets.every((a) => a.category == MarketCategory.stock), 'only stocks', isTrue),
        ),
      );
    });
  });
}
