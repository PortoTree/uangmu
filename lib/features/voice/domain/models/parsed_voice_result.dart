import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';

enum VoiceIntent {
  recordTransaction,
  financialQuery,
  unknown,
}

class ParsedTransactionItem {
  final TransactionType type;
  final double amount;
  final String notes;
  final String? categoryHint;
  final String? walletHint;
  final String? relativeDate;
  final String? resolvedWalletId;
  final String? resolvedCategoryId;
  final DateTime resolvedDate;

  const ParsedTransactionItem({
    required this.type,
    required this.amount,
    required this.notes,
    this.categoryHint,
    this.walletHint,
    this.relativeDate,
    this.resolvedWalletId,
    this.resolvedCategoryId,
    required this.resolvedDate,
  });

  bool get isExpense => type == TransactionType.expense;
  bool get isIncome => type == TransactionType.income;

  ParsedTransactionItem copyWith({
    TransactionType? type,
    double? amount,
    String? notes,
    String? categoryHint,
    String? walletHint,
    String? relativeDate,
    String? resolvedWalletId,
    String? resolvedCategoryId,
    DateTime? resolvedDate,
  }) {
    return ParsedTransactionItem(
      type: type ?? this.type,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
      categoryHint: categoryHint ?? this.categoryHint,
      walletHint: walletHint ?? this.walletHint,
      relativeDate: relativeDate ?? this.relativeDate,
      resolvedWalletId: resolvedWalletId ?? this.resolvedWalletId,
      resolvedCategoryId: resolvedCategoryId ?? this.resolvedCategoryId,
      resolvedDate: resolvedDate ?? this.resolvedDate,
    );
  }
}

class FinancialQueryParam {
  final String? metric;
  final String? category;
  final String? period;
  final String? wallet;

  const FinancialQueryParam({
    this.metric,
    this.category,
    this.period,
    this.wallet,
  });

  factory FinancialQueryParam.fromJson(Map<String, dynamic> json) {
    return FinancialQueryParam(
      metric: json['metric'] as String?,
      category: json['category'] as String?,
      period: json['period'] as String?,
      wallet: json['wallet'] as String?,
    );
  }
}

class ParsedVoiceResult {
  final String rawTranscript;
  final VoiceIntent intent;
  final List<ParsedTransactionItem> transactions;
  final String? conversationalResponse;
  final FinancialQueryParam? queryParameters;

  const ParsedVoiceResult({
    required this.rawTranscript,
    required this.intent,
    this.transactions = const [],
    this.conversationalResponse,
    this.queryParameters,
  });
}

