import 'package:equatable/equatable.dart';
import '../../domain/models/market_asset.dart';

abstract class MarketEvent extends Equatable {
  const MarketEvent();

  @override
  List<Object?> get props => [];
}

class LoadMarketEvent extends MarketEvent {
  const LoadMarketEvent();
}

class RefreshMarketEvent extends MarketEvent {
  const RefreshMarketEvent();
}

class FilterMarketCategoryEvent extends MarketEvent {
  final MarketCategory? category;

  const FilterMarketCategoryEvent(this.category);

  @override
  List<Object?> get props => [category];
}

class SelectAssetDetailEvent extends MarketEvent {
  final String symbol;
  final MarketTimeRange range;

  const SelectAssetDetailEvent(this.symbol, {this.range = MarketTimeRange.oneDay});

  @override
  List<Object?> get props => [symbol, range];
}
