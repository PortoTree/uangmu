import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../domain/models/market_asset.dart';

abstract class MarketRemoteDataSource {
  Future<MarketAsset> fetchYahooQuote({
    required String symbol,
    required String name,
    required MarketCategory category,
    String range = '1d',
    String interval = '5m',
  });

  Future<MarketAsset> fetchAntamGoldPrice();

  Future<MarketAsset> fetchFrankfurterRate({
    required String from,
    String to = 'IDR',
  });
}

class MarketRemoteDataSourceImpl implements MarketRemoteDataSource {
  final http.Client client;

  MarketRemoteDataSourceImpl({http.Client? client}) : client = client ?? http.Client();

  @override
  Future<MarketAsset> fetchYahooQuote({
    required String symbol,
    required String name,
    required MarketCategory category,
    String range = '1d',
    String interval = '5m',
  }) async {
    final url = Uri.parse(
      'https://query1.finance.yahoo.com/v8/finance/chart/$symbol?interval=$interval&range=$range',
    );

    final response = await client.get(url, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      'Accept': 'application/json',
    });

    if (response.statusCode != 200) {
      throw Exception('Failed to fetch Yahoo Finance quote for $symbol: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final result = data['chart']?['result']?[0];
    if (result == null) {
      throw Exception('Empty or invalid chart result for $symbol');
    }

    final meta = result['meta'] as Map<String, dynamic>;
    final double currentPrice = (meta['regularMarketPrice'] as num?)?.toDouble() ?? 0.0;
    final double previousClose = (meta['chartPreviousClose'] as num?)?.toDouble() ?? currentPrice;
    final double changeAmount = currentPrice - previousClose;
    final double changePercent = previousClose != 0 ? (changeAmount / previousClose) * 100 : 0.0;

    final List<double> sparklinePoints = [];
    final quoteList = result['indicators']?['quote']?[0]?['close'] as List<dynamic>?;
    if (quoteList != null) {
      for (final val in quoteList) {
        if (val is num) {
          sparklinePoints.add(val.toDouble());
        }
      }
    }

    return MarketAsset(
      id: symbol,
      name: name,
      category: category,
      currentPrice: currentPrice,
      previousClose: previousClose,
      changeAmount: changeAmount,
      changePercent: changePercent,
      lastUpdated: DateTime.now(),
      sparklinePoints: sparklinePoints,
      additionalDetails: {
        'dayHigh': meta['regularMarketDayHigh'],
        'dayLow': meta['regularMarketDayLow'],
        'volume': meta['regularMarketVolume'],
      },
    );
  }

  static double _convertGoldFuturesToIdrPerGram(
    double futuresUsd,
    double usdIdrRate, {
    double multiplier = 1.13824,
  }) {
    // 1 Troy Ounce = 31.1034768 grams
    final double spotIdrPerGram = (futuresUsd * usdIdrRate) / 31.1034768;
    return ((spotIdrPerGram * multiplier) / 1000).round() * 1000.0;
  }

  @override
  Future<MarketAsset> fetchAntamGoldPrice() async {
    // Primary endpoint: public Indo-Gold API endpoint
    final url = Uri.parse('https://logammulia.vercel.app/api/v1/gold');

    try {
      final response = await client.get(url, headers: {
        'Accept': 'application/json',
      });

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'] ?? body;
        final double pricePerGram = (data['price_per_gram'] ?? data['sell'] ?? data['harga_beli'] as num?)?.toDouble() ?? 2514000.0;
        final double buybackPerGram = (data['buyback_per_gram'] ?? data['buyback'] ?? data['harga_jual'] as num?)?.toDouble() ?? 2272000.0;
        final double previousPrice = (data['previous_price'] ?? data['yesterday_price'] as num?)?.toDouble() ?? (pricePerGram - 5000.0);
        final double changeAmount = (data['change'] as num?)?.toDouble() ?? (pricePerGram - previousPrice);
        final double changePercent = previousPrice > 0 ? (changeAmount / previousPrice) * 100 : 0.0;

        return MarketAsset(
          id: 'ANTAM_GOLD',
          name: 'Emas Antam (1 gr)',
          category: MarketCategory.gold,
          currentPrice: pricePerGram,
          previousClose: previousPrice,
          changeAmount: changeAmount,
          changePercent: changePercent,
          lastUpdated: DateTime.now(),
          sparklinePoints: [previousPrice, pricePerGram],
          additionalDetails: {
            'buybackPrice': buybackPerGram,
          },
        );
      }
    } catch (_) {
      // Fallback: estimate from global Gold futures (GC=F) in IDR if Indo-Gold is unavailable
    }

    try {
      final goldFutures = await fetchYahooQuote(
        symbol: 'GC=F',
        name: 'Emas Spot Dunia',
        category: MarketCategory.gold,
      );
      final usdRateAsset = await fetchYahooQuote(
        symbol: 'USDIDR=X',
        name: 'USD/IDR',
        category: MarketCategory.forex,
      );

      final double goldFuturesUsd = goldFutures.currentPrice;
      final double usdIdrRate = usdRateAsset.currentPrice;

      if (goldFuturesUsd > 0 && usdIdrRate > 0) {
        final double pricePerGram = _convertGoldFuturesToIdrPerGram(
          goldFuturesUsd,
          usdIdrRate,
          multiplier: 1.13824,
        );
        final double buybackPerGram = _convertGoldFuturesToIdrPerGram(
          goldFuturesUsd,
          usdIdrRate,
          multiplier: 1.02868,
        );

        final double changePercent = goldFutures.changePercent;
        final double previousPrice = (changePercent != -100)
            ? pricePerGram / (1 + (changePercent / 100))
            : pricePerGram;
        final double changeAmount = pricePerGram - previousPrice;

        final List<double> sparklinePoints = goldFutures.sparklinePoints.isNotEmpty
            ? goldFutures.sparklinePoints
                .map((point) => _convertGoldFuturesToIdrPerGram(point, usdIdrRate, multiplier: 1.13824))
                .toList()
            : [previousPrice, pricePerGram];

        return MarketAsset(
          id: 'ANTAM_GOLD',
          name: 'Emas Antam (1 gr)',
          category: MarketCategory.gold,
          currentPrice: pricePerGram,
          previousClose: previousPrice,
          changeAmount: changeAmount,
          changePercent: changePercent,
          lastUpdated: DateTime.now(),
          sparklinePoints: sparklinePoints,
          additionalDetails: {
            'buybackPrice': buybackPerGram,
          },
        );
      }
    } catch (_) {
      // Fall through to offline baseline
    }

    // Default fallback baseline if network or endpoint fails
    return MarketAsset.defaultAntamGold();
  }

  @override
  Future<MarketAsset> fetchFrankfurterRate({
    required String from,
    String to = 'IDR',
  }) async {
    final url = Uri.parse('https://api.frankfurter.app/latest?from=$from&to=$to');
    final response = await client.get(url);

    if (response.statusCode != 200) {
      throw Exception('Failed to fetch Frankfurter rate: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final double rate = (data['rates']?[to] as num?)?.toDouble() ?? 0.0;

    return MarketAsset(
      id: '$from$to',
      name: from,
      category: MarketCategory.forex,
      currentPrice: rate,
      previousClose: rate,
      changeAmount: 0.0,
      changePercent: 0.0,
      lastUpdated: DateTime.now(),
    );
  }
}
