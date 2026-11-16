import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/market/presentation/bloc/market_bloc.dart';
import 'package:uangmu/features/market/presentation/bloc/market_event.dart';
import 'package:uangmu/features/market/presentation/screens/market_monitor_screen.dart';
import 'package:uangmu/features/market/presentation/widgets/market_detail_bottom_sheet.dart';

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
      sparklinePoints: [7150.0, 7160.0, 7180.0],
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
      sparklinePoints: [1490000.0, 1492000.0, 1495000.0],
    ),
  ];

  final List<MarketAsset> mockAssets = [
    MarketAsset(
      id: 'BBCA.JK',
      name: 'Bank Central Asia',
      category: MarketCategory.stock,
      currentPrice: 10250.0,
      previousClose: 10100.0,
      changeAmount: 150.0,
      changePercent: 1.48,
      lastUpdated: DateTime(2026, 11, 16),
      sparklinePoints: [10100.0, 10200.0, 10250.0],
    ),
  ];

  @override
  Future<List<MarketAsset>> getMarketHighlights() async => mockHighlights;

  @override
  Future<List<MarketAsset>> getAllAssets() async => [...mockHighlights, ...mockAssets];

  @override
  Future<List<MarketAsset>> getAssetsByCategory(MarketCategory category) async {
    final all = await getAllAssets();
    return all.where((a) => a.category == category).toList();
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
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('MarketMonitorScreen renders hero tickers and asset list', (tester) async {
    final repository = MockMarketRepository();
    final marketBloc = MarketBloc(repository: repository);
    marketBloc.add(const LoadMarketEvent());

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<MarketBloc>.value(
          value: marketBloc,
          child: const MarketMonitorScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify IHSG and Emas Antam appear
    expect(find.text('IHSG'), findsWidgets);
    expect(find.text('Emas Antam'), findsWidgets);

    // Verify BBCA appears
    expect(find.text('BBCA'), findsOneWidget);
    expect(find.text('Bank Central Asia'), findsOneWidget);
  });

  testWidgets('Tapping Hero Ticker opens MarketDetailBottomSheet with smooth curve', (tester) async {
    final repository = MockMarketRepository();
    final marketBloc = MarketBloc(repository: repository);
    marketBloc.add(const LoadMarketEvent());

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<MarketBloc>.value(
          value: marketBloc,
          child: const MarketMonitorScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap on the first IHSG ticker card
    final ihsgTicker = find.text('IHSG').first;
    expect(ihsgTicker, findsOneWidget);
    await tester.tap(ihsgTicker);
    await tester.pumpAndSettle();

    // Verify detail sheet is visible
    expect(find.byType(MarketDetailBottomSheet), findsOneWidget);
    expect(find.text('Penutupan Sebelumnya'), findsOneWidget);
    expect(find.text('1 Hari'), findsOneWidget);
    expect(find.text('1 Minggu'), findsOneWidget);
    expect(find.text('1 Bulan'), findsOneWidget);
  });
}
