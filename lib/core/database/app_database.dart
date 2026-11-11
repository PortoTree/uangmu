import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Wallets, Categories, Transactions, OfflineVoiceQueues])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'uangmu_db');
  }

  // --- Wallet Queries ---
  Stream<List<WalletEntry>> watchAllActiveWallets() {
    return (select(wallets)
          ..where((tbl) => tbl.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.isDefault), (t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<WalletEntry>> getAllActiveWallets() {
    return (select(wallets)
          ..where((tbl) => tbl.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.isDefault), (t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<WalletEntry?> getDefaultWallet() {
    return (select(wallets)
          ..where((tbl) => tbl.isDefault.equals(true) & tbl.isActive.equals(true))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<int> insertWallet(WalletsCompanion wallet) async {
    return transaction(() async {
      // If this wallet is marked as default, unset other wallets as default
      if (wallet.isDefault.present && wallet.isDefault.value == true) {
        await (update(wallets)..where((t) => t.isDefault.equals(true)))
            .write(const WalletsCompanion(isDefault: Value(false)));
      }
      return into(wallets).insert(wallet);
    });
  }

  Future<bool> setDefaultWallet(String walletId) async {
    return transaction(() async {
      // Unset all default
      await (update(wallets)..where((t) => t.isDefault.equals(true)))
          .write(const WalletsCompanion(isDefault: Value(false)));

      // Set target wallet as default
      final updated = await (update(wallets)..where((t) => t.id.equals(walletId)))
          .write(const WalletsCompanion(isDefault: Value(true)));
      return updated > 0;
    });
  }

  Future<bool> updateWalletBalance(String walletId, double newBalance) async {
    final updated = await (update(wallets)..where((t) => t.id.equals(walletId)))
        .write(WalletsCompanion(
          balance: Value(newBalance),
          updatedAt: Value(DateTime.now()),
        ));
    return updated > 0;
  }

  Future<int> deleteWallet(String walletId) {
    // Soft delete: mark isActive = false
    return (update(wallets)..where((t) => t.id.equals(walletId)))
        .write(WalletsCompanion(
          isActive: const Value(false),
          syncStatus: const Value('pending_delete'),
          updatedAt: Value(DateTime.now()),
        ));
  }
}
