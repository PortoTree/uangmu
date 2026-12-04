import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';

enum TransactionType {
  expense,
  income,
  transfer;

  String get value => name;

  static TransactionType fromString(String val) {
    final normalized = val.toLowerCase().trim();
    if (normalized == 'income') {
      return TransactionType.income;
    }
    if (normalized == 'transfer' || normalized == 'swap') {
      return TransactionType.transfer;
    }
    return TransactionType.expense;
  }
}

class TransactionModel {
  final String id;
  final String? userId;
  final String walletId;
  final String? targetWalletId;
  final String? categoryId;
  final String type; // income, expense, transfer
  final double amount;
  final String? notes;
  final DateTime transactionDate;
  final String? rawVoiceTranscript;
  final DateTime createdAt;

  // Joined relations
  final WalletModel? wallet;
  final WalletModel? targetWallet;
  final CategoryModel? category;

  const TransactionModel({
    required this.id,
    this.userId,
    required this.walletId,
    this.targetWalletId,
    this.categoryId,
    required this.type,
    required this.amount,
    this.notes,
    required this.transactionDate,
    this.rawVoiceTranscript,
    required this.createdAt,
    this.wallet,
    this.targetWallet,
    this.category,
  });

  bool get isExpense => type == 'expense';
  bool get isIncome => type == 'income';
  bool get isTransfer => type == 'transfer';
}

