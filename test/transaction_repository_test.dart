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
}

