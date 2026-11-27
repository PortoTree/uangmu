import '../models/wallet_model.dart';

abstract class WalletRepository {
  Stream<List<WalletModel>> watchWallets();
  Future<List<WalletModel>> getWallets();
  Future<WalletModel?> getDefaultWallet();
  Future<void> createWallet({
    required String name,
    required String type,
    double initialBalance = 0.0,
    double? targetAmount,
    bool isDefault = false,
  });
  Future<void> updateBalance(String walletId, double newBalance);
  Future<void> setDefaultWallet(String walletId);
  Future<void> deleteWallet(String walletId);
}

