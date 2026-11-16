enum MarketCategory {
  stock,
  gold,
  forex,
}

enum MarketTimeRange {
  oneDay,
  oneWeek,
  oneMonth,
}

class MarketAsset {
  final String id;
  final String name;
  final MarketCategory category;
  final double currentPrice;
  final double previousClose;
  final double changeAmount;
  final double changePercent;
  final DateTime lastUpdated;
  final List<double> sparklinePoints;
  final Map<String, dynamic>? additionalDetails;

  const MarketAsset({
    required this.id,
    required this.name,
    required this.category,
    required this.currentPrice,
    required this.previousClose,
    required this.changeAmount,
    required this.changePercent,
    required this.lastUpdated,
    this.sparklinePoints = const [],
    this.additionalDetails,
  });

  bool get isPositive => changeAmount >= 0;

  double? get highPrice =>
      (additionalDetails?['high'] as num?)?.toDouble() ??
      (sparklinePoints.isNotEmpty
          ? sparklinePoints.reduce((a, b) => a > b ? a : b)
          : currentPrice);

  double? get lowPrice =>
      (additionalDetails?['low'] as num?)?.toDouble() ??
      (sparklinePoints.isNotEmpty
          ? sparklinePoints.reduce((a, b) => a < b ? a : b)
          : currentPrice);

  int? get volume => (additionalDetails?['volume'] as num?)?.toInt();
}
