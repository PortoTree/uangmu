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
  Future<void> updateWallet({
    required String walletId,
    required String name,
    required String type,
    required double balance,
    double? targetAmount,
  });
  Future<void> setDefaultWallet(String walletId);
  Future<void> reorderWallets(List<String> walletIds);
  Future<void> deleteWallet(String walletId);
}
