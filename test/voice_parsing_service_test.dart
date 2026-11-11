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
  });
}
