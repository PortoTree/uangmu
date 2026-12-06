import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/reminder/data/services/reminder_storage.dart';
import 'package:uangmu/features/reminder/domain/services/smart_reminder_evaluator.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';

void main() {
  final now = DateTime(2026, 12, 10, 14, 0);
  final foodCat = CategoryModel(
    id: 'cat_makanan',
    name: 'Makanan & Minuman',
    type: 'expense',
    icon: 'fastfood_rounded',
    createdAt: now,
  );
  final bcaWallet = WalletModel(
    id: 'w_bca',
    name: 'BCA',
    type: 'bank',
    balance: 150000,
    isDefault: true,
    isActive: true,
    createdAt: now,
    updatedAt: now,
  );
  final savingsWallet = WalletModel(
    id: 'w_dana_darurat',
    name: 'Dana Darurat',
    type: 'savings',
    balance: 850000,
    targetAmount: 1000000,
    isDefault: false,
    isActive: true,
    createdAt: now,
    updatedAt: now,
  );

  const evaluator = SmartReminderEvaluator();

  group('SmartReminderEvaluator', () {
    test('counts child-category expense limit by label and notes', () {
      final rule = CategoryRuleModel(
        id: 'rule_kopi',
        parentCategoryId: 'cat_makanan',
        label: 'Kopi',
        nominal: 100000,
        period: 'monthly',
        type: 'expense',
        createdAt: now,
        updatedAt: now,
      );
      final transactions = [
        TransactionModel(
          id: 'tx_kopi',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 125000,
          notes: 'Kopi siang',
          transactionDate: now,
          createdAt: now,
          category: foodCat,
          wallet: bcaWallet,
        ),
      ];

      final result = evaluator.evaluate(
        reminders: const [],
        settings: const ReminderSettings(autoOverspendingAlert: false),
        wallets: [bcaWallet],
        transactions: transactions,
        triggeredKeys: {},
        categoryRules: [rule],
        referenceDate: now,
      );

      expect(result.alerts.where((alert) => alert.title.contains('Kopi')).length, 1);
      expect(result.ruleStatuses[rule.id]?.progress, closeTo(1.0, 0.01));
    });

    test('detects spending limit 80% warning & 100% exceeded with anti-spam cooldown', () {
      final limitRule = ReminderItem(
        id: 'lim_food',
        title: 'Batas Jajan Bulanan',
        amount: 500000,
        frequency: ReminderFrequency.monthly,
        scheduledAt: now,
        type: ReminderType.spendingLimit,
        categoryId: 'cat_makanan',
        categoryName: 'Makanan & Minuman',
      );

      final tx85 = [
        TransactionModel(
          id: 'tx_1',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 425000,
          notes: 'Makan minggu 1-2',
          transactionDate: DateTime(2026, 12, 5),
          createdAt: now,
          category: foodCat,
          wallet: bcaWallet,
        ),
      ];

      final firstEval = evaluator.evaluate(
        reminders: [limitRule],
        settings: const ReminderSettings(autoOverspendingAlert: false, autoSavingsMilestone: false),
        wallets: [bcaWallet],
        transactions: tx85,
        triggeredKeys: {},
        referenceDate: now,
      );

      expect(firstEval.alerts.length, 1);
      expect(firstEval.alerts.first.title, contains('Mendekati Batas'));
      expect(firstEval.ruleStatuses['lim_food']?.progress, closeTo(0.85, 0.01));

      // Re-evaluating with updated cooldown keys does NOT duplicate alert
      final secondEval = evaluator.evaluate(
        reminders: [limitRule],
        settings: const ReminderSettings(autoOverspendingAlert: false, autoSavingsMilestone: false),
        wallets: [bcaWallet],
        transactions: tx85,
        triggeredKeys: firstEval.updatedTriggeredKeys,
        referenceDate: now,
      );
      expect(secondEval.alerts, isEmpty);

      // Adding another 100k pushes over 100% -> triggers 100% alert once
      final tx105 = [
        ...tx85,
        TransactionModel(
          id: 'tx_2',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 100000,
          notes: 'Makan malam',
          transactionDate: now,
          createdAt: now,
          category: foodCat,
          wallet: bcaWallet,
        ),
      ];
      final thirdEval = evaluator.evaluate(
        reminders: [limitRule],
        settings: const ReminderSettings(autoOverspendingAlert: false, autoSavingsMilestone: false),
        wallets: [bcaWallet],
        transactions: tx105,
        triggeredKeys: firstEval.updatedTriggeredKeys,
        referenceDate: now,
      );
      expect(thirdEval.alerts.length, 1);
      expect(thirdEval.alerts.first.title, contains('Batas Terlewati'));
    });

    test('detects savings milestone (80%), low wallet balance, and overspending spike', () {
      final lowBalRule = ReminderItem(
        id: 'low_bca',
        title: 'Saldo BCA Menipis',
        amount: 200000,
        frequency: ReminderFrequency.daily,
        scheduledAt: now,
        type: ReminderType.lowBalance,
        walletId: 'w_bca',
        walletName: 'BCA',
      );

      // Past days avg = 50,000/day; today expense = 150,000 (>50% spike)
      final transactions = [
        TransactionModel(
          id: 'tx_p1',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 50000,
          transactionDate: DateTime(2026, 12, 8),
          createdAt: now,
        ),
        TransactionModel(
          id: 'tx_p2',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 50000,
          transactionDate: DateTime(2026, 12, 9),
          createdAt: now,
        ),
        TransactionModel(
          id: 'tx_today',
          walletId: 'w_bca',
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 150000,
          transactionDate: now,
          createdAt: now,
        ),
      ];

      final res = evaluator.evaluate(
        reminders: [lowBalRule],
        settings: const ReminderSettings(
          autoOverspendingAlert: true,
          overspendingSpikePercent: 50,
          autoSavingsMilestone: true,
        ),
        wallets: [bcaWallet, savingsWallet],
        transactions: transactions,
        triggeredKeys: {},
        referenceDate: now,
      );

      expect(res.alerts.length, 3);
      expect(res.alerts.any((a) => a.title.contains('Saldo Menipis')), isTrue);
      expect(res.alerts.any((a) => a.title.contains('Boros')), isTrue);
      expect(res.alerts.any((a) => a.title.contains('Target Tabungan') && a.title.contains('80%')), isTrue);
      expect(res.isOverspendingToday, isTrue);
    });
  });
}
