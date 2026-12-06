import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/wallet_repository.dart';
import 'wallet_event.dart';
import 'wallet_state.dart';

class WalletBloc extends Bloc<WalletEvent, WalletState> {
  final WalletRepository walletRepository;
  StreamSubscription? _walletsSubscription;

  WalletBloc({required this.walletRepository}) : super(const WalletState()) {
    on<LoadWalletsEvent>(_onLoadWallets);
    on<WalletsUpdatedEvent>(_onWalletsUpdated);
    on<CreateWalletEvent>(_onCreateWallet);
    on<UpdateWalletEvent>(_onUpdateWallet);
    on<SetDefaultWalletEvent>(_onSetDefaultWallet);
    on<ReorderWalletsEvent>(_onReorderWallets);
    on<DeleteWalletEvent>(_onDeleteWallet);

    // Start watching database changes
    _walletsSubscription = walletRepository.watchWallets().listen((wallets) {
      add(WalletsUpdatedEvent(wallets));
    });
  }

  Future<void> _onLoadWallets(
    LoadWalletsEvent event,
    Emitter<WalletState> emit,
  ) async {
    emit(state.copyWith(status: WalletStatus.loading));
    try {
      final wallets = await walletRepository.getWallets();
      emit(state.copyWith(status: WalletStatus.loaded, wallets: wallets));
    } catch (e) {
      emit(
        state.copyWith(status: WalletStatus.error, errorMessage: e.toString()),
      );
    }
  }

  void _onWalletsUpdated(WalletsUpdatedEvent event, Emitter<WalletState> emit) {
    emit(state.copyWith(status: WalletStatus.loaded, wallets: event.wallets));
  }

  Future<void> _onCreateWallet(
    CreateWalletEvent event,
    Emitter<WalletState> emit,
  ) async {
    try {
      await walletRepository.createWallet(
        name: event.name,
        type: event.type,
        initialBalance: event.initialBalance,
        targetAmount: event.targetAmount,
        isDefault: event.isDefault,
      );
    } catch (e) {
      emit(
        state.copyWith(status: WalletStatus.error, errorMessage: e.toString()),
      );
    }
  }

  Future<void> _onUpdateWallet(
    UpdateWalletEvent event,
    Emitter<WalletState> emit,
  ) async {
    try {
      await walletRepository.updateWallet(
        walletId: event.walletId,
        name: event.name,
        type: event.type,
        balance: event.balance,
        targetAmount: event.targetAmount,
      );
    } catch (e) {
      emit(
        state.copyWith(status: WalletStatus.error, errorMessage: e.toString()),
      );
    }
  }

  Future<void> _onSetDefaultWallet(
    SetDefaultWalletEvent event,
    Emitter<WalletState> emit,
  ) async {
    try {
      await walletRepository.setDefaultWallet(event.walletId);
    } catch (e) {
      emit(
        state.copyWith(status: WalletStatus.error, errorMessage: e.toString()),
      );
    }
  }

  Future<void> _onReorderWallets(
    ReorderWalletsEvent event,
    Emitter<WalletState> emit,
  ) async {
    try {
      await walletRepository.reorderWallets(event.walletIds);
    } catch (_) {}
  }

  Future<void> _onDeleteWallet(
    DeleteWalletEvent event,
    Emitter<WalletState> emit,
  ) async {
    try {
      await walletRepository.deleteWallet(event.walletId);
    } catch (e) {
      emit(
        state.copyWith(status: WalletStatus.error, errorMessage: e.toString()),
      );
    }
  }

  @override
  Future<void> close() {
    _walletsSubscription?.cancel();
    return super.close();
  }
}
