import '../../domain/models/market_asset.dart';
import '../../domain/repositories/market_repository.dart';
import '../datasources/market_remote_data_source.dart';

class MarketRepositoryImpl implements MarketRepository {
  final MarketRemoteDataSource remoteDataSource;

  // In-memory cache for offline resiliency
  final Map<String, MarketAsset> _cache = {};

  MarketRepositoryImpl({required this.remoteDataSource});

  static const List<Map<String, String>> _topStocks = [
    {'symbol': '^JKSE', 'name': 'IHSG (Indeks Gabungan)'},
    {'symbol': 'BBCA.JK', 'name': 'Bank Central Asia'},
    {'symbol': 'BBRI.JK', 'name': 'Bank Rakyat Indonesia'},
    {'symbol': 'BMRI.JK', 'name': 'Bank Mandiri'},
    {'symbol': 'TLKM.JK', 'name': 'Telkom Indonesia'},
    {'symbol': 'ASII.JK', 'name': 'Astra International'},
    {'symbol': 'BBNI.JK', 'name': 'Bank Negara Indonesia'},
    {'symbol': 'GOTO.JK', 'name': 'GoTo Gojek Tokopedia'},
  ];

  static const List<Map<String, String>> _forexPairs = [
    {'symbol': 'USDIDR=X', 'name': 'US Dollar'},
    {'symbol': 'SGDIDR=X', 'name': 'Singapore Dollar'},
    {'symbol': 'EURIDR=X', 'name': 'Euro'},
    {'symbol': 'JPYIDR=X', 'name': 'Japanese Yen (100)'},
    {'symbol': 'MYRIDR=X', 'name': 'Malaysian Ringgit'},
    {'symbol': 'SARIDR=X', 'name': 'Saudi Riyal'},
  ];

  @override
  Future<List<MarketAsset>> getMarketHighlights() async {
    final List<MarketAsset> highlights = [];

    // 1. IHSG
    try {
      final ihsg = await remoteDataSource.fetchYahooQuote(
        symbol: '^JKSE',
        name: 'IHSG',
        category: MarketCategory.stock,
      );
      _cache[ihsg.id] = ihsg;
      highlights.add(ihsg);
    } catch (_) {
      if (_cache.containsKey('^JKSE')) {
        highlights.add(_cache['^JKSE']!);
      } else {
        highlights.add(MarketAsset(
          id: '^JKSE',
          name: 'IHSG',
          category: MarketCategory.stock,
          currentPrice: 7180.50,
          previousClose: 7150.00,
          changeAmount: 30.50,
          changePercent: 0.43,
          lastUpdated: DateTime(2026, 11, 16),
          sparklinePoints: const [7140, 7155, 7170, 7180.5],
        ));
      }
    }

    // 2. BBCA
    try {
      final bbca = await remoteDataSource.fetchYahooQuote(
        symbol: 'BBCA.JK',
        name: 'Bank Central Asia',
        category: MarketCategory.stock,
      );
      _cache[bbca.id] = bbca;
      highlights.add(bbca);
    } catch (_) {
      if (_cache.containsKey('BBCA.JK')) {
        highlights.add(_cache['BBCA.JK']!);
      } else {
        highlights.add(MarketAsset(
          id: 'BBCA.JK',
          name: 'Bank Central Asia',
          category: MarketCategory.stock,
          currentPrice: 10250.0,
          previousClose: 10100.0,
          changeAmount: 150.0,
          changePercent: 1.485,
          lastUpdated: DateTime.now(),
          sparklinePoints: const [10100, 10175, 10250],
        ));
      }
    }

    // 3. USD / IDR
    try {
      final usd = await remoteDataSource.fetchYahooQuote(
        symbol: 'USDIDR=X',
        name: 'USD / IDR',
        category: MarketCategory.forex,
      );
      _cache[usd.id] = usd;
      highlights.add(usd);
    } catch (_) {
      if (_cache.containsKey('USDIDR=X')) {
        highlights.add(_cache['USDIDR=X']!);
      } else {
        highlights.add(MarketAsset(
          id: 'USDIDR=X',
          name: 'USD / IDR',
          category: MarketCategory.forex,
          currentPrice: 15820.0,
          previousClose: 15850.0,
          changeAmount: -30.0,
          changePercent: -0.19,
          lastUpdated: DateTime(2026, 11, 16),
          sparklinePoints: const [15860, 15840, 15820],
        ));
      }
    }

    return highlights;
  }

  @override
  Future<List<MarketAsset>> getAssetsByCategory(MarketCategory category) async {
    final List<MarketAsset> results = [];

    switch (category) {
      case MarketCategory.stock:
        for (final item in _topStocks) {
          try {
            final asset = await remoteDataSource.fetchYahooQuote(
              symbol: item['symbol']!,
              name: item['name']!,
              category: MarketCategory.stock,
            );
            _cache[asset.id] = asset;
            results.add(asset);
          } catch (_) {
            if (_cache.containsKey(item['symbol'])) {
              results.add(_cache[item['symbol']!]!);
            } else {
              results.add(MarketAsset(
                id: item['symbol']!,
                name: item['name']!,
                category: MarketCategory.stock,
                currentPrice: 10000.0,
                previousClose: 9900.0,
                changeAmount: 100.0,
                changePercent: 1.01,
                lastUpdated: DateTime.now(),
                sparklinePoints: const [9800, 9900, 10000],
              ));
            }
          }
        }
        break;

      case MarketCategory.forex:
        for (final item in _forexPairs) {
          try {
            final asset = await remoteDataSource.fetchYahooQuote(
              symbol: item['symbol']!,
              name: item['name']!,
              category: MarketCategory.forex,
            );
            _cache[asset.id] = asset;
            results.add(asset);
          } catch (_) {
            if (_cache.containsKey(item['symbol'])) {
              results.add(_cache[item['symbol']!]!);
            } else {
              results.add(MarketAsset(
                id: item['symbol']!,
                name: item['name']!,
                category: MarketCategory.forex,
                currentPrice: 15800.0,
                previousClose: 15800.0,
                changeAmount: 0.0,
                changePercent: 0.0,
                lastUpdated: DateTime.now(),
              ));
            }
          }
        }
        break;
    }

    return results;
  }

  @override
  Future<List<MarketAsset>> getAllAssets() async {
    final stocks = await getAssetsByCategory(MarketCategory.stock);
    final forex = await getAssetsByCategory(MarketCategory.forex);
    return [...stocks, ...forex];
  }

  @override
  Future<MarketAsset?> getAssetDetail(String symbol, {MarketTimeRange range = MarketTimeRange.oneDay}) async {
    if (_cache.containsKey(symbol)) {
      return _cache[symbol];
    }
    final all = await getAllAssets();
    try {
      return all.firstWhere((a) => a.id == symbol);
    } catch (_) {
      return null;
    }
  }
}
