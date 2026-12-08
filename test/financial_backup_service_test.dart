import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/drift.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/backup/data/financial_backup_service.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/reminder/data/services/reminder_storage.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FinancialBackupService', () {
    late AppDatabase sourceDb;
    late AppDatabase targetDb;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      sourceDb = AppDatabase(NativeDatabase.memory());
      targetDb = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await sourceDb.close();
      await targetDb.close();
    });

    test(
      'restores missing records without replacing or duplicating local data',
      () async {
        final date = DateTime.utc(2026, 12, 1);
        await sourceDb
            .into(sourceDb.wallets)
            .insert(
              WalletsCompanion.insert(
                id: 'wallet-1',
                name: 'Arsip Cash',
                balance: const Value(75000),
                isDefault: const Value(true),
                createdAt: Value(date),
                updatedAt: Value(date),
              ),
            );
        await sourceDb
            .into(sourceDb.categories)
            .insert(
              CategoriesCompanion.insert(
                id: 'category-food',
                name: 'Makanan',
                type: 'expense',
                isCustom: const Value(true),
                createdAt: Value(date),
              ),
            );
        await sourceDb
            .into(sourceDb.categoryRules)
            .insert(
              CategoryRulesCompanion.insert(
                id: 'rule-coffee',
                parentCategoryId: 'category-food',
                label: 'Kopi',
                nominal: const Value(150000),
                period: const Value('monthly'),
                type: 'expense',
                createdAt: Value(date),
                updatedAt: Value(date),
              ),
            );
        await sourceDb
            .into(sourceDb.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: 'tx-1',
                walletId: 'wallet-1',
                categoryId: const Value('category-food'),
                type: 'expense',
                amount: 25000,
                notes: const Value('Kopi sore'),
                transactionDate: date,
                createdAt: Value(date),
              ),
            );

        const sourceReminders = ReminderStorage();
        await sourceReminders.saveReminders([
          ReminderItem(
            id: 'reminder-1',
            title: 'Bayar listrik',
            amount: 200000,
            frequency: ReminderFrequency.monthly,
            scheduledAt: date,
          ),
        ]);

        final service = FinancialBackupService(
          database: sourceDb,
          reminderStorage: sourceReminders,
        );
        final archive = await service.createArchive(
          password: 'backup-pass-2026',
        );
        await sourceReminders.saveReminders([]);

        await targetDb
            .into(targetDb.wallets)
            .insert(
              WalletsCompanion.insert(
                id: 'wallet-1',
                name: 'Data lokal',
                balance: const Value(90000),
                isDefault: const Value(true),
                createdAt: Value(date),
                updatedAt: Value(date),
              ),
            );
        await targetDb
            .into(targetDb.categories)
            .insert(
              CategoriesCompanion.insert(
                id: 'category-food',
                name: 'Kategori lokal',
                type: 'expense',
                isCustom: const Value(true),
                createdAt: Value(date),
              ),
            );

        final targetReminders = const ReminderStorage();
        final restoreService = FinancialBackupService(
          database: targetDb,
          reminderStorage: targetReminders,
        );
        final preview = await restoreService.previewArchive(
          archive,
          password: 'backup-pass-2026',
        );
        expect(preview.wallets, 1);
        expect(preview.categories, 1);
        expect(preview.categoryRules, 1);
        expect(preview.transactions, 1);
        expect(preview.reminders, 1);
        expect(await targetDb.select(targetDb.transactions).get(), isEmpty);
        expect(await targetReminders.loadReminders(), isEmpty);

        final firstRestore = await restoreService.restoreArchive(
          archive,
          password: 'backup-pass-2026',
        );

        final wallet = await (targetDb.select(
          targetDb.wallets,
        )..where((row) => row.id.equals('wallet-1'))).getSingle();
        expect(wallet.name, 'Data lokal');
        expect(wallet.balance, 90000);
        expect(firstRestore.walletsAdded, 0);
        expect(firstRestore.transactionsAdded, 1);
        expect(firstRestore.categoryRulesAdded, 1);
        expect(firstRestore.remindersAdded, 1);

        final secondRestore = await restoreService.restoreArchive(
          archive,
          password: 'backup-pass-2026',
        );
        expect(secondRestore.transactionsAdded, 0);
        expect(
          await targetDb.select(targetDb.transactions).get(),
          hasLength(1),
        );
        expect(await targetReminders.loadReminders(), hasLength(1));
      },
    );
  });
}
