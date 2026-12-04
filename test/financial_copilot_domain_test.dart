import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/services/financial_query_executor.dart';
import 'package:uangmu/features/voice/domain/services/financial_snapshot_builder.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';

void main() {
  final refDate = DateTime(2026, 12, 10, 14, 0);

  WalletModel makeWallet({
    required String id,
    required String name,
    String type = 'bank',
    required double balance,
    double? targetAmount,
    bool isDefault = false,
  }) {
    return WalletModel(
      id: id,
      name: name,
      type: type,
      balance: balance,
      targetAmount: targetAmount,
      isDefault: isDefault,
      createdAt: refDate,
      updatedAt: refDate,
    );
  }

  TransactionModel makeTx({
    required String id,
    required String walletId,
    String? targetWalletId,
    String? categoryId,
    String? categoryName,
    String? walletName,
    String? targetWalletName,
    required String type,
    required double amount,
    String? notes,
    required DateTime date,
  }) {
    return TransactionModel(
      id: id,
      walletId: walletId,
      targetWalletId: targetWalletId,
      categoryId: categoryId,
      type: type,
      amount: amount,
      notes: notes,
      transactionDate: date,
      createdAt: date,
      wallet: makeWallet(id: walletId, name: walletName ?? 'BCA', balance: 0),
      targetWallet: targetWalletId != null
          ? makeWallet(id: targetWalletId, name: targetWalletName ?? 'GoPay', balance: 0)
          : null,
      category: categoryId != null
          ? CategoryModel(
              id: categoryId,
              name: categoryName ?? 'Lainnya',
              type: type,
              createdAt: date,
            )
          : null,
    );
  }

  group('FinancialSnapshotBuilder', () {
    const builder = FinancialSnapshotBuilder();

    test('computes balances, savings progress, cashflow excluding transfers, and top categories', () {
      final wallets = [
        makeWallet(id: 'w1', name: 'BCA', balance: 1500000, isDefault: true),
        makeWallet(id: 'w2', name: 'GoPay', type: 'ewallet', balance: 300000),
        makeWallet(
          id: 'w3',
          name: 'Dana Darurat',
          type: 'savings',
          balance: 2000000,
          targetAmount: 10000000,
        ),
      ];

      final txs = [
        // Current month (Dec 2026)
        makeTx(
          id: 't1',
          walletId: 'w1',
          categoryId: 'cat_gaji',
          categoryName: 'Gaji',
          type: 'income',
          amount: 5000000,
          notes: 'Gaji Desember',
          date: DateTime(2026, 12, 1),
        ),
        makeTx(
          id: 't2',
          walletId: 'w1',
          categoryId: 'cat_makanan',
          categoryName: 'Makanan & Minuman',
          type: 'expense',
          amount: 150000,
          notes: 'Makan Siang',
          date: DateTime(2026, 12, 5),
        ),
        makeTx(
          id: 't3',
          walletId: 'w2',
          walletName: 'GoPay',
          categoryId: 'cat_transportasi',
          categoryName: 'Transportasi',
          type: 'expense',
          amount: 50000,
          notes: 'Bensin Motor',
          date: DateTime(2026, 12, 8),
        ),
        // Transfer Swap/Pindah MUST be excluded from expense & income totals
        makeTx(
          id: 't4',
          walletId: 'w1',
          targetWalletId: 'w2',
          type: 'transfer',
          amount: 400000,
          notes: 'Swap BCA ke GoPay',
          date: DateTime(2026, 12, 9),
        ),
        // Previous month (Nov 2026)
        makeTx(
          id: 't5',
          walletId: 'w1',
          categoryId: 'cat_gaji',
          categoryName: 'Gaji',
          type: 'income',
          amount: 4500000,
          notes: 'Gaji November',
          date: DateTime(2026, 11, 25),
        ),
        makeTx(
          id: 't6',
          walletId: 'w1',
          categoryId: 'cat_belanja',
          categoryName: 'Belanja',
          type: 'expense',
          amount: 300000,
          notes: 'Belanja Bulanan',
          date: DateTime(2026, 11, 20),
        ),
      ];

      final snapshot = builder.build(
        wallets: wallets,
        transactions: txs,
        referenceDate: refDate,
      );

      expect(snapshot.totalBalance, 3800000);
      expect(snapshot.currentMonthIncome, 5000000);
      expect(snapshot.currentMonthExpense, 200000);
      expect(snapshot.currentMonthNet, 4800000);
      expect(snapshot.previousMonthIncome, 4500000);
      expect(snapshot.previousMonthExpense, 300000);
      expect(snapshot.topExpenseCategories.first.name, 'Makanan & Minuman');
      expect(snapshot.topExpenseCategories.first.amount, 150000);

      final savingsSummary = snapshot.walletSummaries.firstWhere((w) => w.id == 'w3');
      expect(savingsSummary.targetAmount, 10000000);
      expect(savingsSummary.remainingTarget, 8000000);

      final prompt = snapshot.toPromptText();
      expect(prompt, contains('Dana Darurat'));
      expect(prompt, contains('Makanan & Minuman'));
      expect(prompt, contains('t4'));
    });
  });

  group('FinancialQueryExecutor', () {
    late AppDatabase db;
    late WalletRepositoryImpl walletRepo;
    late CategoryRepositoryImpl categoryRepo;
    late TransactionRepositoryImpl txRepo;
    const executor = FinancialQueryExecutor();

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      walletRepo = WalletRepositoryImpl(database: db);
      categoryRepo = CategoryRepositoryImpl(database: db);
      txRepo = TransactionRepositoryImpl(database: db);
      await categoryRepo.initDefaultCategories();
    });

    tearDown(() async {
      await db.close();
    });

    test('executes historical query by period & keyword while excluding transfers from expenses', () async {
      await walletRepo.createWallet(name: 'BCA', type: 'bank', initialBalance: 2000000);
      await walletRepo.createWallet(name: 'GoPay', type: 'ewallet', initialBalance: 500000);
      final wallets = await walletRepo.getWallets();
      final bca = wallets.firstWhere((w) => w.name == 'BCA');
      final gopay = wallets.firstWhere((w) => w.name == 'GoPay');

      await txRepo.createTransaction(
        walletId: bca.id,
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 45000,
        notes: 'Kopi Indomaret',
        transactionDate: DateTime(2026, 11, 15, 10),
      );
      await txRepo.createTransaction(
        walletId: gopay.id,
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 35000,
        notes: 'Bakso Malang',
        transactionDate: DateTime(2026, 12, 4, 12),
      );
      await txRepo.createTransfer(
        sourceWalletId: bca.id,
        targetWalletId: gopay.id,
        amount: 250000,
        notes: 'Swap/Pindah ke GoPay',
        transactionDate: DateTime(2026, 12, 5, 9),
      );

      final lastMonthCoffee = await executor.execute(
        params: const FinancialQueryParam(
          metric: 'total_expense',
          period: 'last_month',
          keyword: 'indomaret',
          needsLocalQuery: true,
        ),
        transactionRepository: txRepo,
        wallets: wallets,
        referenceDate: refDate,
      );

      expect(lastMonthCoffee.totalAmount, 45000);
      expect(lastMonthCoffee.transactionCount, 1);
      expect(lastMonthCoffee.visualCard.type, AiVisualCardType.transactionList);

      final decExpenses = await executor.execute(
        params: const FinancialQueryParam(
          metric: 'total_expense',
          period: 'current_month',
          needsLocalQuery: true,
        ),
        transactionRepository: txRepo,
        wallets: wallets,
        referenceDate: refDate,
      );

      // Must only count Bakso Malang (35,000), excluding the 250,000 Swap/Pindah transfer!
      expect(decExpenses.totalAmount, 35000);
      expect(decExpenses.transactionCount, 1);
      expect(decExpenses.visualCard.type, AiVisualCardType.categoryBreakdown);
    });
  });
}
