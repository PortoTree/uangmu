import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';

void main() {
  group('VoiceParsingService', () {
    late VoiceParsingService service;
    late List<WalletModel> wallets;
    late List<CategoryModel> categories;
    late VoiceParsingContext context;
    final now = DateTime(2026, 11, 11, 10, 0, 0);

    setUp(() {
      service = VoiceParsingService();
      wallets = [
        WalletModel(
          id: 'w-1',
          name: 'Seabank',
          type: 'bank',
          balance: 90000,
          isDefault: true,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        WalletModel(
          id: 'w-2',
          name: 'GoPay',
          type: 'ewallet',
          balance: 50000,
          isDefault: false,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      categories = [
        CategoryModel(
          id: 'cat_makanan',
          name: 'Makanan & Minuman',
          type: 'expense',
          icon: 'fastfood_rounded',
          createdAt: now,
        ),
        CategoryModel(
          id: 'cat_transportasi',
          name: 'Transportasi',
          type: 'expense',
          icon: 'directions_car_rounded',
          createdAt: now,
        ),
        CategoryModel(
          id: 'cat_lainnya_exp',
          name: 'Lainnya',
          type: 'expense',
          icon: 'category_rounded',
          createdAt: now,
        ),
      ];

      context = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
        referenceDate: now,
      );
    });

    test('should parse single transaction and resolve wallet, category and relative date', () {
      const jsonResponse = '''
      {
        "intent": "record_transaction",
        "transactions": [
          {
            "type": "expense",
            "amount": 25000,
            "notes": "Makan siang pecel lele",
            "category_hint": "makanan",
            "wallet_hint": "gopay",
            "relative_date": "yesterday"
          }
        ]
      }
      ''';

      final result = service.parseNluResponse(
        jsonResponse,
        context: context,
        rawTranscript: 'makan siang pecel lele kemarin 25 ribu pakai gopay',
      );

      expect(result.intent, VoiceIntent.recordTransaction);
      expect(result.transactions.length, 1);

      final tx = result.transactions.first;
      expect(tx.type, TransactionType.expense);
      expect(tx.isExpense, true);
      expect(tx.amount, 25000.0);
      expect(tx.notes, 'Makan siang pecel lele');
      expect(tx.resolvedWalletId, 'w-2'); // Matched GoPay
      expect(tx.resolvedCategoryId, 'cat_makanan'); // Matched Makanan & Minuman
      expect(tx.resolvedDate.day, 10); // Yesterday
    });

    test('should fallback to default wallet and Lainnya category if hints do not match', () {
      const jsonResponse = '''
      {
        "intent": "record_transaction",
        "transactions": [
          {
            "type": "expense",
            "amount": 10000,
            "notes": "Beli pulsa",
            "category_hint": "unknown_cat",
            "wallet_hint": null,
            "relative_date": "today"
          }
        ]
      }
      ''';

      final result = service.parseNluResponse(
        jsonResponse,
        context: context,
        rawTranscript: 'beli pulsa sepuluh ribu',
      );

      expect(result.transactions.first.resolvedWalletId, 'w-1'); // Default Seabank
      expect(result.transactions.first.resolvedCategoryId, 'cat_lainnya_exp'); // Fallback category
      expect(result.transactions.first.resolvedDate.day, 11); // Today
    });

    test('should parse multi-item transactions correctly', () {
      const jsonResponse = '''
      ```json
      {
        "intent": "record_transaction",
        "transactions": [
          {
            "type": "expense",
            "amount": 15000,
            "notes": "Kopi kenangan",
            "category_hint": "makanan",
            "wallet_hint": "seabank",
            "relative_date": "today"
          },
          {
            "type": "expense",
            "amount": 5000,
            "notes": "Parkir",
            "category_hint": "transportasi",
            "wallet_hint": "seabank",
            "relative_date": "today"
          }
        ]
      }
      ```
      ''';

      final result = service.parseNluResponse(
        jsonResponse,
        context: context,
        rawTranscript: 'beli kopi kenangan 15 ribu sama parkir 5 ribu pakai seabank',
      );

      expect(result.intent, VoiceIntent.recordTransaction);
      expect(result.transactions.length, 2);
      expect(result.transactions[0].amount, 15000.0);
      expect(result.transactions[0].resolvedCategoryId, 'cat_makanan');
      expect(result.transactions[1].amount, 5000.0);
      expect(result.transactions[1].resolvedCategoryId, 'cat_transportasi');
    });

    test('uses configured child income nominal when amount is omitted', () {
      final contextWithSalaryRule = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
        referenceDate: now,
        categoryRules: [
          CategoryRuleModel(
            id: 'rule_gaji',
            parentCategoryId: 'cat_gaji',
            label: 'Gaji Bulanan',
            nominal: 1500000,
            period: 'monthly',
            type: 'income',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      const jsonResponse = '''
      {
        "intent": "record_transaction",
        "transactions": [{
          "type": "income",
          "amount": 0,
          "notes": "Gaji Bulanan",
          "category_hint": "gaji",
          "wallet_hint": "seabank",
          "relative_date": "today"
        }]
      }
      ''';

      final result = service.parseNluResponse(
        jsonResponse,
        context: contextWithSalaryRule,
        rawTranscript: 'gajiku masuk',
      );

      expect(result.transactions.first.amount, 1500000.0);
    });

    test('should parse financial query intent', () {
      const jsonResponse = '''
      {
        "intent": "financial_query",
        "query_parameters": {
          "metric": "total_expense",
          "category": "makanan",
          "period": "current_month"
        },
        "conversational_response": "Bulan ini kamu sudah menghabiskan Rp 850.000 untuk kategori makanan."
      }
      ''';

      final result = service.parseNluResponse(
        jsonResponse,
        context: context,
        rawTranscript: 'berapa pengeluaran makananku bulan ini?',
      );

      expect(result.intent, VoiceIntent.financialQuery);
      expect(result.transactions, isEmpty);
      expect(result.conversationalResponse, contains('Rp 850.000'));
      expect(result.queryParameters?.category, 'makanan');
    });

    test('should parse financial_advice, transfer_wallet, edit_transaction, delete_transaction, visual_card, and followups', () {
      final recentTx = TransactionModel(
        id: 'tx-copy-1',
        walletId: 'w-2',
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 25000,
        notes: 'Kopi Kenangan',
        transactionDate: now,
        createdAt: now,
        wallet: wallets[1],
        category: categories.first,
      );
      final copilotContext = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
        referenceDate: now,
        recentTransactions: [recentTx],
      );

      // 1. financial_advice with visual card + followups
      final advice = service.parseNluResponse(
        '''
        {
          "intent": "financial_advice",
          "conversational_response": "Cashflow kamu masih surplus, aman beli sepatu kalau tetap sisihkan 20% tabungan.",
          "visual_card": {
            "type": "cashflow_summary",
            "title": "Cashflow Bulan Ini",
            "total_income": 5000000,
            "total_expense": 1200000,
            "net_cashflow": 3800000
          },
          "suggested_followups": ["Cek kategori paling boros", "Lihat progres tabungan"]
        }
        ''',
        context: copilotContext,
      );
      expect(advice.intent, VoiceIntent.financialAdvice);
      expect(advice.visualCard?.type, AiVisualCardType.cashflowSummary);
      expect(advice.visualCard?.netCashflow, 3800000);
      expect(advice.suggestedFollowups, ['Cek kategori paling boros', 'Lihat progres tabungan']);

      // 2. transfer_wallet (Swap/Pindah)
      final transfer = service.parseNluResponse(
        '''
        {
          "intent": "transfer_wallet",
          "transfer": {
            "source_wallet_hint": "seabank",
            "target_wallet_hint": "gopay",
            "amount": 200000,
            "notes": "Topup GoPay bulanan",
            "relative_date": "today"
          },
          "conversational_response": "Siap, aku buatkan konfirmasi Swap/Pindah Rp 200.000 dari Seabank ke GoPay."
        }
        ''',
        context: copilotContext,
      );
      expect(transfer.intent, VoiceIntent.transferWallet);
      expect(transfer.transfer?.resolvedSourceWalletId, 'w-1');
      expect(transfer.transfer?.resolvedTargetWalletId, 'w-2');
      expect(transfer.transfer?.amount, 200000);

      // 3. edit_transaction resolving target by keyword when id missing
      final edit = service.parseNluResponse(
        '''
        {
          "intent": "edit_transaction",
          "mutation": {
            "target_summary": "kopi kenangan",
            "new_amount": 35000,
            "new_notes": "Kopi Kenangan Jumbo"
          }
        }
        ''',
        context: copilotContext,
      );
      expect(edit.intent, VoiceIntent.editTransaction);
      expect(edit.mutation?.isDelete, isFalse);
      expect(edit.mutation?.targetTransactionId, 'tx-copy-1');
      expect(edit.mutation?.originalAmount, 25000);
      expect(edit.mutation?.newAmount, 35000);

      // 4. delete_transaction resolving by explicit id
      final del = service.parseNluResponse(
        '''
        {
          "intent": "delete_transaction",
          "mutation": {
            "target_transaction_id": "tx-copy-1",
            "target_summary": "Kopi Kenangan"
          }
        }
        ''',
        context: copilotContext,
      );
      expect(del.intent, VoiceIntent.deleteTransaction);
      expect(del.mutation?.isDelete, isTrue);
      expect(del.mutation?.targetTransactionId, 'tx-copy-1');

      // 5. create_reminder for spending_limit
      final reminder = service.parseNluResponse(
        '''
        {
          "intent": "create_reminder",
          "reminder": {
            "reminder_type": "spending_limit",
            "title": "Batas Jajan Bulanan",
            "amount": 500000,
            "frequency": "monthly",
            "category_hint": "makanan",
            "time": "09:00"
          },
          "conversational_response": "Siap, aku siapkan batas pengeluaran makanan Rp 500.000/bulan."
        }
        ''',
        context: copilotContext,
      );
      expect(reminder.intent, VoiceIntent.createReminder);
      expect(reminder.reminder?.reminderType, 'spending_limit');
      expect(reminder.reminder?.amount, 500000);
      expect(reminder.reminder?.resolvedCategoryId, 'cat_makanan');

      // 6. edit_wallet can change balance, type, name and make it default
      final walletEdit = service.parseNluResponse(
        '''
        {
          "intent": "edit_wallet",
          "wallet_action": {
            "wallet_hint": "gopay",
            "name": "GoPay Utama",
            "type": "ewallet",
            "balance": 750000,
            "is_default": true
          },
          "conversational_response": "Siap, dompet GoPay diubah dan dijadikan dompet utama."
        }
        ''',
        context: copilotContext,
      );
      expect(walletEdit.intent, VoiceIntent.editWallet);
      expect(walletEdit.walletAction?.resolvedWalletId, 'w-2');
      expect(walletEdit.walletAction?.name, 'GoPay Utama');
      expect(walletEdit.walletAction?.type, 'ewallet');
      expect(walletEdit.walletAction?.balance, 750000);
      expect(walletEdit.walletAction?.isDefault, isTrue);
    });
  });
}
