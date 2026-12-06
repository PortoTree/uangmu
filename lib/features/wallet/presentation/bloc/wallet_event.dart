import 'package:equatable/equatable.dart';
import '../../domain/models/wallet_model.dart';

abstract class WalletEvent extends Equatable {
  const WalletEvent();

  @override
  List<Object?> get props => [];
}

class LoadWalletsEvent extends WalletEvent {
  const LoadWalletsEvent();
}

class CreateWalletEvent extends WalletEvent {
  final String name;
  final String type;
  final double initialBalance;
  final double? targetAmount;
  final bool isDefault;

  const CreateWalletEvent({
    required this.name,
    required this.type,
    this.initialBalance = 0.0,
    this.targetAmount,
    this.isDefault = false,
  });

  @override
  List<Object?> get props => [
    name,
    type,
    initialBalance,
    targetAmount,
    isDefault,
  ];
}

class UpdateWalletEvent extends WalletEvent {
  final String walletId;
  final String name;
  final String type;
  final double balance;
  final double? targetAmount;

  const UpdateWalletEvent({
    required this.walletId,
    required this.name,
    required this.type,
    required this.balance,
    this.targetAmount,
  });

  @override
  List<Object?> get props => [walletId, name, type, balance, targetAmount];
}

class SetDefaultWalletEvent extends WalletEvent {
  final String walletId;

  const SetDefaultWalletEvent(this.walletId);

  @override
  List<Object?> get props => [walletId];
}

class ReorderWalletsEvent extends WalletEvent {
  final List<String> walletIds;

  const ReorderWalletsEvent(this.walletIds);

  @override
  List<Object?> get props => [walletIds];
}

class DeleteWalletEvent extends WalletEvent {
  final String walletId;

  const DeleteWalletEvent(this.walletId);

  @override
  List<Object?> get props => [walletId];
}

class WalletsUpdatedEvent extends WalletEvent {
  final List<WalletModel> wallets;

  const WalletsUpdatedEvent(this.wallets);

  @override
  List<Object?> get props => [wallets];
}
