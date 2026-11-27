import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Wallets, Categories, Transactions, OfflineVoiceQueues])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(wallets, wallets.targetAmount);
          }
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'uangmu_db',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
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

  // --- Category Queries ---
  Future<void> seedInitialCategoriesIfEmpty() async {
    final count = await (select(categories)..limit(1)).get();
    if (count.isNotEmpty) return;

    final defaultCategories = [
      // Expenses
      CategoriesCompanion.insert(
        id: 'cat_makanan',
        name: 'Makanan & Minuman',
        type: 'expense',
        icon: const Value('fastfood_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_transportasi',
        name: 'Transportasi',
        type: 'expense',
        icon: const Value('directions_car_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_belanja',
        name: 'Belanja',
        type: 'expense',
        icon: const Value('shopping_bag_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_tagihan',
        name: 'Tagihan & Utilitas',
        type: 'expense',
        icon: const Value('receipt_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_hiburan',
        name: 'Hiburan',
        type: 'expense',
        icon: const Value('movie_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_kesehatan',
        name: 'Kesehatan',
        type: 'expense',
        icon: const Value('medical_services_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_lainnya_exp',
        name: 'Lainnya',
        type: 'expense',
        icon: const Value('more_horiz_rounded'),
        isCustom: const Value(false),
      ),
      // Incomes
      CategoriesCompanion.insert(
        id: 'cat_gaji',
        name: 'Gaji',
        type: 'income',
        icon: const Value('payments_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_bonus',
        name: 'Bonus & Hadiah',
        type: 'income',
        icon: const Value('redeem_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_investasi',
        name: 'Investasi',
        type: 'income',
        icon: const Value('trending_up_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_lainnya_inc',
        name: 'Lainnya',
        type: 'income',
        icon: const Value('more_horiz_rounded'),
        isCustom: const Value(false),
      ),
    ];

    await batch((b) {
      b.insertAll(categories, defaultCategories);
    });
  }

  Stream<List<CategoryEntry>> watchCategoriesByType(String type) {
    return (select(categories)..where((t) => t.type.equals(type))).watch();
  }

  Future<List<CategoryEntry>> getCategoriesByType(String type) {
    return (select(categories)..where((t) => t.type.equals(type))).get();
  }

  Future<int> insertCategory(CategoriesCompanion category) {
    return into(categories).insert(category);
  }

  Future<CategoryEntry?> findCategoryByNameOrKeyword(String keyword, String type) async {
    final lowerKeyword = keyword.toLowerCase();
    final all = await (select(categories)..where((t) => t.type.equals(type))).get();
    for (final cat in all) {
      if (cat.name.toLowerCase().contains(lowerKeyword) ||
          lowerKeyword.contains(cat.name.toLowerCase())) {
        return cat;
      }
    }
    return null;
  }

  // --- Transaction Queries with Atomic Balance Mutex ---
  Stream<List<TransactionWithDetails>> watchRecentTransactions({int limit = 50}) {
    final query = select(transactions).join([
      innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
      leftOuterJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(transactions.syncStatus.isNotValue('pending_delete'))
      ..orderBy([OrderingTerm.desc(transactions.transactionDate)])
      ..limit(limit);

    return query.watch().map((rows) {
      return rows.map((row) {
        return TransactionWithDetails(
          transaction: row.readTable(transactions),
          wallet: row.readTable(wallets),
          category: row.readTableOrNull(categories),
        );
      }).toList();
    });
  }

  Future<List<TransactionWithDetails>> getRecentTransactions({int limit = 50}) async {
    final query = select(transactions).join([
      innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
      leftOuterJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(transactions.syncStatus.isNotValue('pending_delete'))
      ..orderBy([OrderingTerm.desc(transactions.transactionDate)])
      ..limit(limit);

    final rows = await query.get();
    return rows.map((row) {
      return TransactionWithDetails(
        transaction: row.readTable(transactions),
        wallet: row.readTable(wallets),
        category: row.readTableOrNull(categories),
      );
    }).toList();
  }

  /// Inserts a transaction and atomically updates the wallet balance
  Future<void> insertTransactionAtomic(TransactionsCompanion transactionData) async {
    await transaction(() async {
      await into(transactions).insert(transactionData);

      final walletId = transactionData.walletId.value;
      final amount = transactionData.amount.value;
      final isExpense = transactionData.type.value == 'expense';

      final currentWallet = await (select(wallets)..where((t) => t.id.equals(walletId))).getSingle();
      final newBalance = isExpense
          ? currentWallet.balance - amount
          : currentWallet.balance + amount;

      await (update(wallets)..where((t) => t.id.equals(walletId))).write(
        WalletsCompanion(
          balance: Value(newBalance),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  /// Inserts multiple transactions atomically and updates respective wallet balances
  Future<void> insertBatchTransactionsAtomic(List<TransactionsCompanion> batchTransactions) async {
    await transaction(() async {
      for (final tx in batchTransactions) {
        await into(transactions).insert(tx);

        final walletId = tx.walletId.value;
        final amount = tx.amount.value;
        final isExpense = tx.type.value == 'expense';

        final currentWallet = await (select(wallets)..where((t) => t.id.equals(walletId))).getSingle();
        final newBalance = isExpense
            ? currentWallet.balance - amount
            : currentWallet.balance + amount;

        await (update(wallets)..where((t) => t.id.equals(walletId))).write(
          WalletsCompanion(
            balance: Value(newBalance),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    });
  }

  /// Deletes a transaction and reverses its effect on wallet balance
  Future<void> deleteTransactionAtomic(String transactionId) async {
    await transaction(() async {
      final tx = await (select(transactions)..where((t) => t.id.equals(transactionId))).getSingleOrNull();
      if (tx == null) return;

      final isExpense = tx.type == 'expense';
      final currentWallet = await (select(wallets)..where((t) => t.id.equals(tx.walletId))).getSingleOrNull();

      if (currentWallet != null) {
        // Rollback balance: if expense rollback -> add back, if income rollback -> subtract
        final newBalance = isExpense
            ? currentWallet.balance + tx.amount
            : currentWallet.balance - tx.amount;

        await (update(wallets)..where((t) => t.id.equals(tx.walletId))).write(
          WalletsCompanion(
            balance: Value(newBalance),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      // Mark transaction as pending_delete or hard delete locally
      await (delete(transactions)..where((t) => t.id.equals(transactionId))).go();
    });
  }
}

class TransactionWithDetails {
  final TransactionEntry transaction;
  final WalletEntry wallet;
  final CategoryEntry? category;

  TransactionWithDetails({
    required this.transaction,
    required this.wallet,
    this.category,
  });
}

