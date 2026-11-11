import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';

enum TransactionType {
  expense,
  income;

  String get value => name;

  static TransactionType fromString(String val) {
    if (val.toLowerCase().trim() == 'income') {
      return TransactionType.income;
    }
    return TransactionType.expense;
  }
}

class TransactionModel {
  final String id;
  final String? userId;
  final String walletId;
  final String? categoryId;
  final String type; // income, expense
  final double amount;
  final String? notes;
  final DateTime transactionDate;
  final String? rawVoiceTranscript;
  final DateTime createdAt;

  // Joined relations
  final WalletModel? wallet;
  final CategoryModel? category;

  const TransactionModel({
    required this.id,
    this.userId,
    required this.walletId,
    this.categoryId,
    required this.type,
    required this.amount,
    this.notes,
    required this.transactionDate,
    this.rawVoiceTranscript,
    required this.createdAt,
    this.wallet,
    this.category,
  });

  bool get isExpense => type == 'expense';
  bool get isIncome => type == 'income';
}

