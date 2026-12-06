import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    CategoryRules,
    Transactions,
    OfflineVoiceQueues,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(wallets, wallets.targetAmount);
      }
      if (from < 3) {
        await m.addColumn(transactions, transactions.targetWalletId);
      }
      if (from < 4) {
        await m.addColumn(wallets, wallets.sortOrder);
      }
      if (from < 5) {
        await m.createTable(categoryRules);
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
          ..orderBy([
            (t) => OrderingTerm.desc(t.isDefault),
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<WalletEntry>> getAllActiveWallets() {
    return (select(wallets)
          ..where((tbl) => tbl.isActive.equals(true))
          ..orderBy([
            (t) => OrderingTerm.desc(t.isDefault),
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .get();
  }

  Future<WalletEntry?> getDefaultWallet() {
    return (select(wallets)
          ..where(
            (tbl) => tbl.isDefault.equals(true) & tbl.isActive.equals(true),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Future<int> insertWallet(WalletsCompanion wallet) async {
    return transaction(() async {
      // If this wallet is marked as default, unset other wallets as default
      if (wallet.isDefault.present && wallet.isDefault.value == true) {
        await (update(wallets)..where((t) => t.isDefault.equals(true))).write(
          const WalletsCompanion(isDefault: Value(false)),
        );
      }
      return into(wallets).insert(wallet);
    });
  }

  Future<void> reorderWallets(List<String> walletIds) async {
    await transaction(() async {
      for (var index = 0; index < walletIds.length; index++) {
        await (update(wallets)..where((t) => t.id.equals(walletIds[index])))
            .write(WalletsCompanion(sortOrder: Value(index)));
      }
    });
  }

  Future<bool> setDefaultWallet(String walletId) async {
    return transaction(() async {
      // Unset all default
      await (update(wallets)..where((t) => t.isDefault.equals(true))).write(
        const WalletsCompanion(isDefault: Value(false)),
      );

      // Set target wallet as default
      final updated =
          await (update(wallets)..where((t) => t.id.equals(walletId))).write(
            const WalletsCompanion(isDefault: Value(true)),
          );
      return updated > 0;
    });
  }

  Future<bool> updateWalletBalance(String walletId, double newBalance) async {
    final updated = await (update(wallets)..where((t) => t.id.equals(walletId)))
        .write(
          WalletsCompanion(
            balance: Value(newBalance),
            updatedAt: Value(DateTime.now()),
          ),
        );
    return updated > 0;
  }

  Future<bool> updateWalletDetails({
    required String walletId,
    required String name,
    required String type,
    required double balance,
    double? targetAmount,
  }) async {
    final updated = await (update(wallets)..where((t) => t.id.equals(walletId)))
        .write(
          WalletsCompanion(
            name: Value(name.trim()),
            type: Value(type),
            balance: Value(balance),
            targetAmount: Value(targetAmount),
            syncStatus: const Value('pending_sync'),
            updatedAt: Value(DateTime.now()),
          ),
        );
    return updated > 0;
  }

  Future<int> deleteWallet(String walletId) {
    // Soft delete: mark isActive = false
    return (update(wallets)..where((t) => t.id.equals(walletId))).write(
      WalletsCompanion(
        isActive: const Value(false),
        syncStatus: const Value('pending_delete'),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // --- Category Queries ---
  Future<void> seedInitialCategoriesIfEmpty() async {
    final count = await (select(categories)..limit(1)).get();
    if (count.isNotEmpty) {
      await (update(categories)..where((t) => t.id.equals('cat_tagihan')))
          .write(const CategoriesCompanion(name: Value('Tagihan')));
      await (update(categories)..where((t) => t.id.equals('cat_bonus'))).write(
        const CategoriesCompanion(name: Value('Bonus')),
      );
      final harian = await (select(
        categories,
      )..where((t) => t.id.equals('cat_harian'))).getSingleOrNull();
      await (delete(categories)..where((t) => t.id.equals('cat_belanja'))).go();
      if (harian == null) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            id: 'cat_harian',
            name: 'Harian',
            type: 'income',
            icon: const Value('payments_rounded'),
            isCustom: const Value(false),
          ),
        );
      }
      final defaults = {
        'cat_makanan': ('Makanan & Minuman', 'expense', 'fastfood_rounded'),
        'cat_transportasi': ('Transportasi', 'expense', 'directions_car_rounded'),
        'cat_tagihan': ('Tagihan', 'expense', 'receipt_rounded'),
        'cat_hiburan': ('Hiburan', 'expense', 'movie_rounded'),
        'cat_kesehatan': ('Kesehatan', 'expense', 'medical_services_rounded'),
        'cat_lainnya_exp': ('Lainnya', 'expense', 'more_horiz_rounded'),
        'cat_gaji': ('Gaji', 'income', 'payments_rounded'),
        'cat_bonus': ('Bonus', 'income', 'redeem_rounded'),
        'cat_lainnya_inc': ('Lainnya', 'income', 'more_horiz_rounded'),
      };
      for (final entry in defaults.entries) {
        final exists = await (select(categories)..where((t) => t.id.equals(entry.key))).getSingleOrNull();
        if (exists == null) {
          await into(categories).insert(
            CategoriesCompanion.insert(
              id: entry.key,
              name: entry.value.$1,
              type: entry.value.$2,
              icon: Value(entry.value.$3),
              isCustom: const Value(false),
            ),
          );
        }
      }
      return;
    }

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
        id: 'cat_tagihan',
        name: 'Tagihan',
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
        name: 'Bonus',
        type: 'income',
        icon: const Value('redeem_rounded'),
        isCustom: const Value(false),
      ),
      CategoriesCompanion.insert(
        id: 'cat_harian',
        name: 'Harian',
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

  Stream<List<CategoryRuleEntry>> watchCategoryRules(String parentCategoryId) {
    return (select(categoryRules)
          ..where(
            (t) =>
                t.parentCategoryId.equals(parentCategoryId) &
                t.isActive.equals(true),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<CategoryRuleEntry>> getAllCategoryRules() {
    return (select(categoryRules)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<List<CategoryRuleEntry>> getCategoryRules(String parentCategoryId) {
    return (select(categoryRules)
          ..where(
            (t) =>
                t.parentCategoryId.equals(parentCategoryId) &
                t.isActive.equals(true),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<int> insertCategoryRule(CategoryRulesCompanion rule) {
    return into(categoryRules).insert(rule);
  }

  Future<int> updateCategoryRule({
    required String ruleId,
    required String label,
    required double nominal,
    required String period,
  }) {
    return (update(categoryRules)..where((t) => t.id.equals(ruleId))).write(
      CategoryRulesCompanion(
        label: Value(label.trim()),
        nominal: Value(nominal),
        period: Value(period),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> deleteCategoryRule(String ruleId) {
    return (update(categoryRules)..where((t) => t.id.equals(ruleId))).write(
      CategoryRulesCompanion(
        isActive: const Value(false),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> updateCategory({required String categoryId, required String name}) {
    return (update(categories)..where((t) => t.id.equals(categoryId))).write(
      CategoriesCompanion(name: Value(name.trim())),
    );
  }

  Future<int> deleteCategory(String categoryId) async {
    await (delete(categoryRules)..where((t) => t.parentCategoryId.equals(categoryId))).go();
    return (delete(categories)..where((t) => t.id.equals(categoryId))).go();
  }

  Future<CategoryEntry?> findCategoryByNameOrKeyword(
    String keyword,
    String type,
  ) async {
    final lowerKeyword = keyword.toLowerCase();
    final all = await (select(
      categories,
    )..where((t) => t.type.equals(type))).get();
    for (final cat in all) {
      if (cat.name.toLowerCase().contains(lowerKeyword) ||
          lowerKeyword.contains(cat.name.toLowerCase())) {
        return cat;
      }
    }
    return null;
  }

  // --- Transaction Queries with Atomic Balance Mutex ---
  List<TransactionWithDetails> _mapJoinedRows(
    List<TypedResult> rows,
    $WalletsTable targetWallets,
  ) {
    return rows.map((row) {
      return TransactionWithDetails(
        transaction: row.readTable(transactions),
        wallet: row.readTable(wallets),
        targetWallet: row.readTableOrNull(targetWallets),
        category: row.readTableOrNull(categories),
      );
    }).toList();
  }

  Stream<List<TransactionWithDetails>> watchRecentTransactions({
    int limit = 50,
  }) {
    final targetWallets = alias(wallets, 'target_wallets');
    final query =
        select(transactions).join([
            innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
            leftOuterJoin(
              targetWallets,
              targetWallets.id.equalsExp(transactions.targetWalletId),
            ),
            leftOuterJoin(
              categories,
              categories.id.equalsExp(transactions.categoryId),
            ),
          ])
          ..where(transactions.syncStatus.isNotValue('pending_delete'))
          ..orderBy([OrderingTerm.desc(transactions.transactionDate)])
          ..limit(limit);

    return query.watch().map((rows) => _mapJoinedRows(rows, targetWallets));
  }

  Future<List<TransactionWithDetails>> getRecentTransactions({
    int limit = 50,
  }) async {
    final targetWallets = alias(wallets, 'target_wallets');
    final query =
        select(transactions).join([
            innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
            leftOuterJoin(
              targetWallets,
              targetWallets.id.equalsExp(transactions.targetWalletId),
            ),
            leftOuterJoin(
              categories,
              categories.id.equalsExp(transactions.categoryId),
            ),
          ])
          ..where(transactions.syncStatus.isNotValue('pending_delete'))
          ..orderBy([OrderingTerm.desc(transactions.transactionDate)])
          ..limit(limit);

    final rows = await query.get();
    return _mapJoinedRows(rows, targetWallets);
  }

  Future<List<TransactionWithDetails>> queryTransactions({
    DateTime? startDate,
    DateTime? endDate,
    String? walletId,
    String? categoryId,
    String? type,
    String? keyword,
    int limit = 200,
  }) async {
    final targetWallets = alias(wallets, 'target_wallets');
    final query = select(transactions).join([
      innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
      leftOuterJoin(
        targetWallets,
        targetWallets.id.equalsExp(transactions.targetWalletId),
      ),
      leftOuterJoin(
        categories,
        categories.id.equalsExp(transactions.categoryId),
      ),
    ]);

    query.where(transactions.syncStatus.isNotValue('pending_delete'));
    if (startDate != null) {
      query.where(transactions.transactionDate.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where(transactions.transactionDate.isSmallerOrEqualValue(endDate));
    }
    if (walletId != null && walletId.isNotEmpty) {
      query.where(
        transactions.walletId.equals(walletId) |
            transactions.targetWalletId.equals(walletId),
      );
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query.where(transactions.categoryId.equals(categoryId));
    }
    if (type != null && type.isNotEmpty) {
      query.where(transactions.type.equals(type));
    }
    if (keyword != null && keyword.trim().isNotEmpty) {
      final pattern = '%${keyword.trim().toLowerCase()}%';
      query.where(
        transactions.notes.lower().like(pattern) |
            categories.name.lower().like(pattern) |
            wallets.name.lower().like(pattern),
      );
    }

    query
      ..orderBy([OrderingTerm.desc(transactions.transactionDate)])
      ..limit(limit);

    final rows = await query.get();
    return _mapJoinedRows(rows, targetWallets);
  }

  Future<void> _adjustWalletBalance(String walletId, double delta) async {
    final currentWallet = await (select(
      wallets,
    )..where((t) => t.id.equals(walletId))).getSingleOrNull();
    if (currentWallet == null) return;

    await (update(wallets)..where((t) => t.id.equals(walletId))).write(
      WalletsCompanion(
        balance: Value(currentWallet.balance + delta),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> _applyTransactionEffect({
    required String type,
    required String walletId,
    String? targetWalletId,
    required double amount,
    bool reverse = false,
  }) async {
    final sign = reverse ? -1.0 : 1.0;
    if (type == 'transfer') {
      await _adjustWalletBalance(walletId, -amount * sign);
      if (targetWalletId != null && targetWalletId.isNotEmpty) {
        await _adjustWalletBalance(targetWalletId, amount * sign);
      }
      return;
    }

    final isExpense = type == 'expense';
    final delta = (isExpense ? -amount : amount) * sign;
    await _adjustWalletBalance(walletId, delta);
  }

  /// Inserts a transaction and atomically updates the wallet balance
  Future<void> insertTransactionAtomic(
    TransactionsCompanion transactionData,
  ) async {
    await transaction(() async {
      await into(transactions).insert(transactionData);
      await _applyTransactionEffect(
        type: transactionData.type.value,
        walletId: transactionData.walletId.value,
        targetWalletId: transactionData.targetWalletId.present
            ? transactionData.targetWalletId.value
            : null,
        amount: transactionData.amount.value,
      );
    });
  }

  /// Inserts multiple transactions atomically and updates respective wallet balances
  Future<void> insertBatchTransactionsAtomic(
    List<TransactionsCompanion> batchTransactions,
  ) async {
    await transaction(() async {
      for (final tx in batchTransactions) {
        await into(transactions).insert(tx);
        await _applyTransactionEffect(
          type: tx.type.value,
          walletId: tx.walletId.value,
          targetWalletId: tx.targetWalletId.present
              ? tx.targetWalletId.value
              : null,
          amount: tx.amount.value,
        );
      }
    });
  }

  /// Transfers balance atomically between two wallets (recorded as Swap/Pindah transfer)
  Future<void> insertTransferAtomic(TransactionsCompanion transferData) async {
    await transaction(() async {
      await into(transactions).insert(transferData);
      await _applyTransactionEffect(
        type: 'transfer',
        walletId: transferData.walletId.value,
        targetWalletId: transferData.targetWalletId.value,
        amount: transferData.amount.value,
      );
    });
  }

  /// Updates an existing transaction and atomically adjusts old & new wallet balances
  Future<void> updateTransactionAtomic({
    required String transactionId,
    required String walletId,
    String? targetWalletId,
    String? categoryId,
    required String type,
    required double amount,
    String? notes,
    required DateTime transactionDate,
  }) async {
    await transaction(() async {
      final oldTx = await (select(
        transactions,
      )..where((t) => t.id.equals(transactionId))).getSingleOrNull();
      if (oldTx == null) return;

      await _applyTransactionEffect(
        type: oldTx.type,
        walletId: oldTx.walletId,
        targetWalletId: oldTx.targetWalletId,
        amount: oldTx.amount,
        reverse: true,
      );

      await (update(
        transactions,
      )..where((t) => t.id.equals(transactionId))).write(
        TransactionsCompanion(
          walletId: Value(walletId),
          targetWalletId: Value(targetWalletId),
          categoryId: Value(categoryId),
          type: Value(type),
          amount: Value(amount),
          notes: Value(notes?.trim()),
          transactionDate: Value(transactionDate),
          syncStatus: const Value('pending_sync'),
        ),
      );

      await _applyTransactionEffect(
        type: type,
        walletId: walletId,
        targetWalletId: targetWalletId,
        amount: amount,
      );
    });
  }

  /// Deletes a transaction and reverses its effect on wallet balance(s)
  Future<void> deleteTransactionAtomic(String transactionId) async {
    await transaction(() async {
      final tx = await (select(
        transactions,
      )..where((t) => t.id.equals(transactionId))).getSingleOrNull();
      if (tx == null) return;

      await _applyTransactionEffect(
        type: tx.type,
        walletId: tx.walletId,
        targetWalletId: tx.targetWalletId,
        amount: tx.amount,
        reverse: true,
      );

      await (delete(
        transactions,
      )..where((t) => t.id.equals(transactionId))).go();
    });
  }
}

class TransactionWithDetails {
  final TransactionEntry transaction;
  final WalletEntry wallet;
  final WalletEntry? targetWallet;
  final CategoryEntry? category;

  TransactionWithDetails({
    required this.transaction,
    required this.wallet,
    this.targetWallet,
    this.category,
  });
}
