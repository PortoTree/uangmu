import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late WalletRepositoryImpl walletRepo;
  late CategoryRepositoryImpl categoryRepo;
  late TransactionRepositoryImpl transactionRepo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    walletRepo = WalletRepositoryImpl(database: db);
    categoryRepo = CategoryRepositoryImpl(database: db);
    transactionRepo = TransactionRepositoryImpl(database: db);

    await categoryRepo.initDefaultCategories();
  });

  tearDown(() async {
    await db.close();
  });

  test('inserting expense transaction atomically reduces wallet balance', () async {
    await walletRepo.createWallet(name: 'BCA', type: 'bank', initialBalance: 100000);
    final wallets = await walletRepo.getWallets();
    final bca = wallets.first;

    final categories = await categoryRepo.getCategories('expense');
    final foodCategory = categories.firstWhere((c) => c.id == 'cat_makanan');

    // Create expense of 25,000
    await transactionRepo.createTransaction(
      walletId: bca.id,
      categoryId: foodCategory.id,
      type: 'expense',
      amount: 25000,
      notes: 'Makan Siang Nasi Padang',
      transactionDate: DateTime.now(),
    );

    // Verify transaction created
    final txs = await transactionRepo.getRecentTransactions();
    expect(txs.length, 1);
    expect(txs.first.amount, 25000);
    expect(txs.first.notes, 'Makan Siang Nasi Padang');
    expect(txs.first.wallet?.name, 'BCA');
    expect(txs.first.category?.name, 'Makanan & Minuman');

    // Verify wallet balance atomically reduced to 75,000
    final updatedWallets = await walletRepo.getWallets();
    expect(updatedWallets.first.balance, 75000);
  });

  test('deleting expense transaction atomically rolls back wallet balance', () async {
    await walletRepo.createWallet(name: 'Cash', type: 'cash', initialBalance: 50000);
    final wallet = (await walletRepo.getWallets()).first;

    await transactionRepo.createTransaction(
      walletId: wallet.id,
      type: 'expense',
      amount: 15000,
      notes: 'Beli Kopi',
      transactionDate: DateTime.now(),
    );

    var wallets = await walletRepo.getWallets();
    expect(wallets.first.balance, 35000);

    final tx = (await transactionRepo.getRecentTransactions()).first;
    await transactionRepo.deleteTransaction(tx.id);

    // Balance should rollback to 50,000
    wallets = await walletRepo.getWallets();
    expect(wallets.first.balance, 50000);

    final remainingTxs = await transactionRepo.getRecentTransactions();
    expect(remainingTxs.isEmpty, isTrue);
  });

  test('batch transaction atomic insertion mutates multiple balances properly', () async {
    await walletRepo.createWallet(name: 'GoPay', type: 'ewallet', initialBalance: 50000);
    await walletRepo.createWallet(name: 'Dompet Tunai', type: 'cash', initialBalance: 20000);

    final wallets = await walletRepo.getWallets();
    final gopay = wallets.firstWhere((w) => w.name == 'GoPay');
    final cash = wallets.firstWhere((w) => w.name == 'Dompet Tunai');

    await transactionRepo.createBatchTransactions([
      TransactionDraft(
        walletId: gopay.id,
        type: 'expense',
        amount: 25000,
        notes: 'Makan Soto',
        transactionDate: DateTime.now(),
      ),
      TransactionDraft(
        walletId: cash.id,
        type: 'expense',
        amount: 2000,
        notes: 'Parkir Motor',
        transactionDate: DateTime.now(),
      ),
    ]);

    final updatedWallets = await walletRepo.getWallets();
    final updatedGopay = updatedWallets.firstWhere((w) => w.name == 'GoPay');
    final updatedCash = updatedWallets.firstWhere((w) => w.name == 'Dompet Tunai');

    expect(updatedGopay.balance, 25000); // 50k - 25k
    expect(updatedCash.balance, 18000);  // 20k - 2k
  });

  test('createTransfer atomically moves balance and deleteTransaction rolls back both wallets', () async {
    await walletRepo.createWallet(name: 'BCA', type: 'bank', initialBalance: 500000);
    await walletRepo.createWallet(name: 'GoPay', type: 'ewallet', initialBalance: 100000);

    final walletsBefore = await walletRepo.getWallets();
    final bca = walletsBefore.firstWhere((w) => w.name == 'BCA');
    final gopay = walletsBefore.firstWhere((w) => w.name == 'GoPay');

    await transactionRepo.createTransfer(
      sourceWalletId: bca.id,
      targetWalletId: gopay.id,
      amount: 200000,
      notes: 'Topup GoPay',
      transactionDate: DateTime(2026, 12, 4, 10),
    );

    final afterTransfer = await walletRepo.getWallets();
    expect(afterTransfer.firstWhere((w) => w.id == bca.id).balance, 300000);
    expect(afterTransfer.firstWhere((w) => w.id == gopay.id).balance, 300000);

    final recent = await transactionRepo.getRecentTransactions();
    expect(recent.length, 1);
    expect(recent.first.isTransfer, isTrue);
    expect(recent.first.targetWallet?.name, 'GoPay');

    await transactionRepo.deleteTransaction(recent.first.id);
    final afterDelete = await walletRepo.getWallets();
    expect(afterDelete.firstWhere((w) => w.id == bca.id).balance, 500000);
    expect(afterDelete.firstWhere((w) => w.id == gopay.id).balance, 100000);
  });

  test('updateTransaction atomically reverses old wallet effect and applies updated values', () async {
    await walletRepo.createWallet(name: 'BCA', type: 'bank', initialBalance: 500000);
    await walletRepo.createWallet(name: 'SeaBank', type: 'bank', initialBalance: 300000);
    final wallets = await walletRepo.getWallets();
    final bca = wallets.firstWhere((w) => w.name == 'BCA');
    final seabank = wallets.firstWhere((w) => w.name == 'SeaBank');

    await transactionRepo.createTransaction(
      walletId: bca.id,
      categoryId: 'cat_makanan',
      type: 'expense',
      amount: 25000,
      notes: 'Kopi susu',
      transactionDate: DateTime(2026, 12, 3),
    );

    final tx = (await transactionRepo.getRecentTransactions()).first;
    await transactionRepo.updateTransaction(
      transactionId: tx.id,
      walletId: seabank.id,
      categoryId: 'cat_makanan',
      type: 'expense',
      amount: 35000,
      notes: 'Kopi susu jumbo',
      transactionDate: DateTime(2026, 12, 4),
    );

    final afterUpdate = await walletRepo.getWallets();
    expect(afterUpdate.firstWhere((w) => w.id == bca.id).balance, 500000);
    expect(afterUpdate.firstWhere((w) => w.id == seabank.id).balance, 265000);

    final updatedTx = (await transactionRepo.getRecentTransactions()).first;
    expect(updatedTx.amount, 35000);
    expect(updatedTx.notes, 'Kopi susu jumbo');
  });

  test('queryTransactions filters by keyword, date range, and type accurately', () async {
    await walletRepo.createWallet(name: 'BCA', type: 'bank', initialBalance: 1000000);
    final bca = (await walletRepo.getWallets()).first;

    await transactionRepo.createTransaction(
      walletId: bca.id,
      categoryId: 'cat_makanan',
      type: 'expense',
      amount: 45000,
      notes: 'Belanja Indomaret',
      transactionDate: DateTime(2026, 11, 15),
    );
    await transactionRepo.createTransaction(
      walletId: bca.id,
      categoryId: 'cat_gaji',
      type: 'income',
      amount: 2000000,
      notes: 'Bonus Proyek',
      transactionDate: DateTime(2026, 12, 2),
    );

    final indomaret = await transactionRepo.queryTransactions(keyword: 'indomaret');
    expect(indomaret.length, 1);
    expect(indomaret.first.amount, 45000);

    final decOnly = await transactionRepo.queryTransactions(
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31, 23, 59),
      type: 'income',
    );
    expect(decOnly.length, 1);
    expect(decOnly.first.notes, 'Bonus Proyek');
  });

  test('migrates SQLite database cleanly from schema v2 to v3 preserving legacy rows', () async {
    final v2Executor = NativeDatabase.memory(
      setup: (rawDb) {
        rawDb.execute('''
          CREATE TABLE wallets (
            id TEXT NOT NULL PRIMARY KEY,
            user_id TEXT,
            name TEXT NOT NULL,
            type TEXT NOT NULL DEFAULT 'cash',
            balance REAL NOT NULL DEFAULT 0.0,
            target_amount REAL,
            is_default INTEGER NOT NULL DEFAULT 0,
            is_active INTEGER NOT NULL DEFAULT 1,
            sync_status TEXT NOT NULL DEFAULT 'synced',
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
            updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
          );
        ''');
        rawDb.execute('''
          CREATE TABLE categories (
            id TEXT NOT NULL PRIMARY KEY,
            user_id TEXT,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            icon TEXT,
            is_custom INTEGER NOT NULL DEFAULT 0,
            sync_status TEXT NOT NULL DEFAULT 'synced',
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
          );
        ''');
        rawDb.execute('''
          CREATE TABLE transactions (
            id TEXT NOT NULL PRIMARY KEY,
            user_id TEXT,
            wallet_id TEXT NOT NULL REFERENCES wallets(id),
            category_id TEXT REFERENCES categories(id),
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            notes TEXT,
            transaction_date INTEGER NOT NULL,
            raw_voice_transcript TEXT,
            sync_status TEXT NOT NULL DEFAULT 'synced',
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
          );
        ''');
        rawDb.execute('''
          CREATE TABLE offline_voice_queues (
            id TEXT NOT NULL PRIMARY KEY,
            local_audio_path TEXT NOT NULL,
            recorded_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
            status TEXT NOT NULL DEFAULT 'pending'
          );
        ''');
        rawDb.execute(
          "INSERT INTO wallets (id, name, type, balance, is_default) VALUES ('w-legacy', 'BCA Lama', 'bank', 500000.0, 1)",
        );
        rawDb.execute(
          "INSERT INTO transactions (id, wallet_id, type, amount, notes, transaction_date) VALUES ('tx-legacy', 'w-legacy', 'expense', 30000.0, 'Nasi Goreng Legacy', 1764806400)",
        );
        rawDb.execute('PRAGMA user_version = 2;');
      },
    );

    final migratedDb = AppDatabase(v2Executor);
    try {
      final migratedTxRepo = TransactionRepositoryImpl(database: migratedDb);
      final migratedWalletRepo = WalletRepositoryImpl(database: migratedDb);

      final legacyTxs = await migratedTxRepo.getRecentTransactions();
      expect(legacyTxs.length, 1);
      expect(legacyTxs.first.id, 'tx-legacy');
      expect(legacyTxs.first.targetWalletId, isNull);

      await migratedWalletRepo.createWallet(name: 'GoPay Baru', type: 'ewallet', initialBalance: 100000);
      final wallets = await migratedWalletRepo.getWallets();
      final gopay = wallets.firstWhere((w) => w.name == 'GoPay Baru');

      await migratedTxRepo.createTransfer(
        sourceWalletId: 'w-legacy',
        targetWalletId: gopay.id,
        amount: 100000,
        notes: 'Swap setelah migrasi',
        transactionDate: DateTime(2026, 12, 4),
      );

      final allTxs = await migratedTxRepo.getRecentTransactions();
      expect(allTxs.length, 2);
      expect(allTxs.first.targetWalletId, gopay.id);
    } finally {
      await migratedDb.close();
    }
  });
}

