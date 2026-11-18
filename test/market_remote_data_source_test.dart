import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/data/datasources/market_remote_data_source.dart';

class MockHttpClient extends http.BaseClient {
  final http.Response Function(http.Request request) handler;
  MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final httpRequest = request as http.Request;
    final response = handler(httpRequest);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

void main() {
  group('MarketRemoteDataSource Tests', () {
    test('should parse Yahoo Finance stock chart response correctly', () async {
      final mockJson = jsonEncode({
        "chart": {
          "result": [
            {
              "meta": {
                "currency": "IDR",
                "symbol": "BBCA.JK",
                "regularMarketPrice": 10250.0,
                "chartPreviousClose": 10100.0,
                "regularMarketDayHigh": 10300.0,
                "regularMarketDayLow": 10075.0,
                "regularMarketVolume": 54200000
              },
              "timestamp": [1700000000, 1700000300, 1700000600],
              "indicators": {
                "quote": [
                  {
                    "close": [10150.0, 10200.0, 10250.0]
                  }
                ]
              }
            }
          ],
          "error": null
        }
      });

      final client = MockHttpClient((request) {
        return http.Response(mockJson, 200, headers: {'content-type': 'application/json'});
      });

      final dataSource = MarketRemoteDataSourceImpl(client: client);
      final asset = await dataSource.fetchYahooQuote(
        symbol: 'BBCA.JK',
        name: 'Bank Central Asia',
        category: MarketCategory.stock,
      );

      expect(asset.id, equals('BBCA.JK'));
      expect(asset.name, equals('Bank Central Asia'));
      expect(asset.category, equals(MarketCategory.stock));
      expect(asset.currentPrice, equals(10250.0));
      expect(asset.previousClose, equals(10100.0));
      expect(asset.changeAmount, equals(150.0));
      expect(asset.changePercent, closeTo(1.485, 0.01));
      expect(asset.sparklinePoints, equals([10150.0, 10200.0, 10250.0]));
    });

    test('should parse Indo-Gold Antam response correctly', () async {
      final mockJson = jsonEncode({
        "success": true,
        "data": {
          "date": "2026-11-16",
          "price_per_gram": 1495000.0,
          "buyback_per_gram": 1342000.0,
          "previous_price": 1490000.0,
          "change": 5000.0
        }
      });

      final client = MockHttpClient((request) {
        return http.Response(mockJson, 200, headers: {'content-type': 'application/json'});
      });

      final dataSource = MarketRemoteDataSourceImpl(client: client);
      final goldAsset = await dataSource.fetchAntamGoldPrice();

      expect(goldAsset.id, equals('ANTAM_GOLD'));
      expect(goldAsset.name, equals('Emas Antam (1 gr)'));
      expect(goldAsset.category, equals(MarketCategory.gold));
      expect(goldAsset.currentPrice, equals(1495000.0));
      expect(goldAsset.previousClose, equals(1490000.0));
      expect(goldAsset.changeAmount, equals(5000.0));
      expect(goldAsset.changePercent, closeTo(0.335, 0.01));
      expect(goldAsset.additionalDetails?['buybackPrice'], equals(1342000.0));
    });

    test('should parse Forex rate from Yahoo Finance correctly', () async {
      final mockJson = jsonEncode({
        "chart": {
          "result": [
            {
              "meta": {
                "currency": "IDR",
                "symbol": "USDIDR=X",
                "regularMarketPrice": 15820.0,
                "chartPreviousClose": 15850.0
              },
              "indicators": {
                "quote": [
                  {
                    "close": [15860.0, 15840.0, 15820.0]
                  }
                ]
              }
            }
          ],
          "error": null
        }
      });

      final client = MockHttpClient((request) {
        return http.Response(mockJson, 200, headers: {'content-type': 'application/json'});
      });

      final dataSource = MarketRemoteDataSourceImpl(client: client);
      final forexAsset = await dataSource.fetchYahooQuote(
        symbol: 'USDIDR=X',
        name: 'US Dollar',
        category: MarketCategory.forex,
      );

      expect(forexAsset.id, equals('USDIDR=X'));
      expect(forexAsset.currentPrice, equals(15820.0));
      expect(forexAsset.changeAmount, equals(-30.0));
      expect(forexAsset.changePercent, closeTo(-0.189, 0.01));
    });

    test('should fallback to live Spot Gold (GC=F) and USD/IDR dynamic estimation when primary endpoint fails', () async {
      final client = MockHttpClient((request) {
        if (request.url.toString().contains('logammulia.vercel.app')) {
          return http.Response('Not found', 404);
        } else if (request.url.toString().contains('GC=F')) {
          final gcJson = jsonEncode({
            "chart": {
              "result": [
                {
                  "meta": {
                    "currency": "USD",
                    "symbol": "GC=F",
                    "regularMarketPrice": 3769.4,
                    "chartPreviousClose": 3864.2
                  },
                  "indicators": {
                    "quote": [
                      {
                        "close": [3864.2, 3769.4]
                      }
                    ]
                  }
                }
              ],
              "error": null
            }
          });
          return http.Response(gcJson, 200, headers: {'content-type': 'application/json'});
        } else if (request.url.toString().contains('USDIDR=X')) {
          final usdJson = jsonEncode({
            "chart": {
              "result": [
                {
                  "meta": {
                    "currency": "IDR",
                    "symbol": "USDIDR=X",
                    "regularMarketPrice": 18225.0,
                    "chartPreviousClose": 18240.0
                  },
                  "indicators": {
                    "quote": [
                      {
                        "close": [18240.0, 18225.0]
                      }
                    ]
                  }
                }
              ],
              "error": null
            }
          });
          return http.Response(usdJson, 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not found', 404);
      });

      final dataSource = MarketRemoteDataSourceImpl(client: client);
      final goldAsset = await dataSource.fetchAntamGoldPrice();

      expect(goldAsset.id, equals('ANTAM_GOLD'));
      // Calculation: (3769.4 * 18225 / 31.1034768) * 1.13824 rounded to thousands = 2514000.0
      expect(goldAsset.currentPrice, equals(2514000.0));
      // Buyback: (3769.4 * 18225 / 31.1034768) * 1.02868 rounded to thousands = 2272000.0
      expect(goldAsset.additionalDetails?['buybackPrice'], equals(2272000.0));
      expect(goldAsset.sparklinePoints.isNotEmpty, isTrue);
    });

    test('should fallback to updated official baseline (2,514,000) when all network calls fail', () async {
      final client = MockHttpClient((request) {
        throw Exception('Network disconnected');
      });

      final dataSource = MarketRemoteDataSourceImpl(client: client);
      final goldAsset = await dataSource.fetchAntamGoldPrice();

      expect(goldAsset.id, equals('ANTAM_GOLD'));
      expect(goldAsset.currentPrice, equals(2514000.0));
      expect(goldAsset.additionalDetails?['buybackPrice'], equals(2272000.0));
    });
  });
}
