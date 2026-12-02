import 'package:equatable/equatable.dart';
import '../../domain/models/wallet_model.dart';

enum WalletStatus { initial, loading, loaded, error }

class WalletState extends Equatable {
  final WalletStatus status;
  final List<WalletModel> wallets;
  final String? errorMessage;

  const WalletState({
    this.status = WalletStatus.initial,
    this.wallets = const [],
    this.errorMessage,
  });

  double get totalBalance =>
      wallets.fold(0.0, (sum, wallet) => sum + wallet.balance);

  WalletModel? get defaultWallet {
    try {
      return wallets.firstWhere((w) => w.isDefault);
    } catch (_) {
      return wallets.isNotEmpty ? wallets.first : null;
    }
  }

  double get defaultWalletBalance => defaultWallet?.balance ?? 0.0;

  List<WalletModel> get otherWallets {
    final primary = defaultWallet;
    if (primary == null) return const [];
    return wallets.where((w) => w.id != primary.id).toList();
  }

  double get otherWalletsBalance =>
      otherWallets.fold(0.0, (sum, wallet) => sum + wallet.balance);

  WalletState copyWith({
    WalletStatus? status,
    List<WalletModel>? wallets,
    String? errorMessage,
  }) {
    return WalletState(
      status: status ?? this.status,
      wallets: wallets ?? this.wallets,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, wallets, errorMessage];
}

