import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/database/app_database.dart';
import '../../domain/models/wallet_model.dart';
import '../../domain/repositories/wallet_repository.dart';

class WalletRepositoryImpl implements WalletRepository {
  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  WalletRepositoryImpl({required this.database});

  @override
  Stream<List<WalletModel>> watchWallets() {
    return database.watchAllActiveWallets().map(
      (entries) => entries.map(_mapToModel).toList(),
    );
  }

  @override
  Future<List<WalletModel>> getWallets() async {
    final entries = await database.getAllActiveWallets();
    return entries.map(_mapToModel).toList();
  }

  @override
  Future<WalletModel?> getDefaultWallet() async {
    final entry = await database.getDefaultWallet();
    if (entry == null) return null;
    return _mapToModel(entry);
  }

  @override
  Future<void> createWallet({
    required String name,
    required String type,
    double initialBalance = 0.0,
    double? targetAmount,
    bool isDefault = false,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    // Check if this is the first wallet, automatically set as default if so
    final existing = await database.getAllActiveWallets();
    final shouldBeDefault = isDefault || existing.isEmpty;

    await database.insertWallet(
      WalletsCompanion(
        id: Value(id),
        name: Value(name.trim()),
        type: Value(type),
        balance: Value(initialBalance),
        targetAmount: Value(targetAmount),
        isDefault: Value(shouldBeDefault),
        isActive: const Value(true),
        syncStatus: const Value('pending_sync'),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  @override
  Future<void> updateBalance(String walletId, double newBalance) async {
    await database.updateWalletBalance(walletId, newBalance);
  }

  @override
  Future<void> updateWallet({
    required String walletId,
    required String name,
    required String type,
    required double balance,
    double? targetAmount,
  }) async {
    await database.updateWalletDetails(
      walletId: walletId,
      name: name,
      type: type,
      balance: balance,
      targetAmount: targetAmount,
    );
  }

  @override
  Future<void> setDefaultWallet(String walletId) async {
    await database.setDefaultWallet(walletId);
  }

  @override
  Future<void> reorderWallets(List<String> walletIds) async {
    await database.reorderWallets(walletIds);
  }

  @override
  Future<void> deleteWallet(String walletId) async {
    await database.deleteWallet(walletId);
  }

  WalletModel _mapToModel(WalletEntry entry) {
    return WalletModel(
      id: entry.id,
      userId: entry.userId,
      name: entry.name,
      type: entry.type,
      balance: entry.balance,
      targetAmount: entry.targetAmount,
      isDefault: entry.isDefault,
      isActive: entry.isActive,
      createdAt: entry.createdAt,
      updatedAt: entry.updatedAt,
    );
  }
}
