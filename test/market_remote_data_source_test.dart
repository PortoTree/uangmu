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
  });
}
