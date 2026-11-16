import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/market_repository.dart';
import 'market_event.dart';
import 'market_state.dart';

class MarketBloc extends Bloc<MarketEvent, MarketState> {
  final MarketRepository repository;

  MarketBloc({required this.repository}) : super(const MarketState()) {
    on<LoadMarketEvent>(_onLoadMarket);
    on<RefreshMarketEvent>(_onRefreshMarket);
    on<FilterMarketCategoryEvent>(_onFilterCategory);
    on<SelectAssetDetailEvent>(_onSelectAssetDetail);
  }

  Future<void> _onLoadMarket(
    LoadMarketEvent event,
    Emitter<MarketState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearErrorMessage: true));
    try {
      final highlights = await repository.getMarketHighlights();
      final assets = await repository.getAllAssets();
      emit(state.copyWith(
        isLoading: false,
        highlights: highlights,
        assets: assets,
        lastUpdated: DateTime.now(),
      ));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onRefreshMarket(
    RefreshMarketEvent event,
    Emitter<MarketState> emit,
  ) async {
    try {
      final highlights = await repository.getMarketHighlights();
      final assets = await repository.getAllAssets();
      emit(state.copyWith(
        highlights: highlights,
        assets: assets,
        lastUpdated: DateTime.now(),
      ));
    } catch (e) {
      emit(state.copyWith(
        errorMessage: e.toString(),
      ));
    }
  }

  void _onFilterCategory(
    FilterMarketCategoryEvent event,
    Emitter<MarketState> emit,
  ) {
    if (event.category == null) {
      emit(state.copyWith(clearSelectedCategory: true));
    } else {
      emit(state.copyWith(selectedCategory: event.category));
    }
  }

  Future<void> _onSelectAssetDetail(
    SelectAssetDetailEvent event,
    Emitter<MarketState> emit,
  ) async {
    emit(state.copyWith(isLoadingDetail: true));
    try {
      final detail = await repository.getAssetDetail(event.symbol, range: event.range);
      emit(state.copyWith(
        isLoadingDetail: false,
        selectedAssetDetail: detail,
      ));
    } catch (e) {
      emit(state.copyWith(
        isLoadingDetail: false,
        errorMessage: e.toString(),
      ));
    }
  }
}
