import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';

double? _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

enum VoiceIntent {
  recordTransaction,
  financialQuery,
  financialAdvice,
  transferWallet,
  editTransaction,
  deleteTransaction,
  createReminder,
  editReminder,
  deleteReminder,
  createWallet,
  editWallet,
  deleteWallet,
  manageCategory,
  unknown,
}

enum AiVisualCardType {
  balanceSummary,
  cashflowSummary,
  categoryBreakdown,
  savingsProgress,
  transactionList,
}

class AiVisualCardItem {
  final String label;
  final double amount;
  final double? secondaryAmount;
  final String? subtitle;
  final double? percentage;
  final String? type;

  const AiVisualCardItem({
    required this.label,
    required this.amount,
    this.secondaryAmount,
    this.subtitle,
    this.percentage,
    this.type,
  });

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'amount': amount,
      'secondaryAmount': secondaryAmount,
      'subtitle': subtitle,
      'percentage': percentage,
      'type': type,
    };
  }

  factory AiVisualCardItem.fromJson(Map<String, dynamic> json) {
    return AiVisualCardItem(
      label: (json['label'] as String?) ?? '',
      amount: _asDouble(json['amount']) ?? 0.0,
      secondaryAmount: _asDouble(
        json['secondaryAmount'] ?? json['secondary_amount'],
      ),
      subtitle: json['subtitle'] as String?,
      percentage: _asDouble(json['percentage']),
      type: json['type'] as String?,
    );
  }
}

class AiVisualCardData {
  final AiVisualCardType type;
  final String title;
  final String? subtitle;
  final double? totalBalance;
  final double? totalIncome;
  final double? totalExpense;
  final double? netCashflow;
  final double? previousIncome;
  final double? previousExpense;
  final List<AiVisualCardItem> items;

  const AiVisualCardData({
    required this.type,
    required this.title,
    this.subtitle,
    this.totalBalance,
    this.totalIncome,
    this.totalExpense,
    this.netCashflow,
    this.previousIncome,
    this.previousExpense,
    this.items = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'title': title,
      'subtitle': subtitle,
      'totalBalance': totalBalance,
      'totalIncome': totalIncome,
      'totalExpense': totalExpense,
      'netCashflow': netCashflow,
      'previousIncome': previousIncome,
      'previousExpense': previousExpense,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  factory AiVisualCardData.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] as String?) ?? '';
    final type = _parseCardType(rawType);
    final rawItems = json['items'] as List<dynamic>? ?? const [];

    return AiVisualCardData(
      type: type,
      title: (json['title'] as String?) ?? '',
      subtitle: json['subtitle'] as String?,
      totalBalance: _asDouble(json['totalBalance'] ?? json['total_balance']),
      totalIncome: _asDouble(json['totalIncome'] ?? json['total_income']),
      totalExpense: _asDouble(json['totalExpense'] ?? json['total_expense']),
      netCashflow: _asDouble(json['netCashflow'] ?? json['net_cashflow']),
      previousIncome: _asDouble(
        json['previousIncome'] ?? json['previous_income'],
      ),
      previousExpense: _asDouble(
        json['previousExpense'] ?? json['previous_expense'],
      ),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(AiVisualCardItem.fromJson)
          .toList(),
    );
  }

  static AiVisualCardType _parseCardType(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'balance_summary':
      case 'balancesummary':
        return AiVisualCardType.balanceSummary;
      case 'cashflow_summary':
      case 'cashflowsummary':
        return AiVisualCardType.cashflowSummary;
      case 'category_breakdown':
      case 'categorybreakdown':
        return AiVisualCardType.categoryBreakdown;
      case 'savings_progress':
      case 'savingsprogress':
        return AiVisualCardType.savingsProgress;
      case 'transaction_list':
      case 'transactionlist':
        return AiVisualCardType.transactionList;
      default:
        return AiVisualCardType.cashflowSummary;
    }
  }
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

class ParsedTransferItem {
  final String? sourceWalletHint;
  final String? targetWalletHint;
  final String? resolvedSourceWalletId;
  final String? resolvedTargetWalletId;
  final double amount;
  final String notes;
  final DateTime resolvedDate;

  const ParsedTransferItem({
    this.sourceWalletHint,
    this.targetWalletHint,
    this.resolvedSourceWalletId,
    this.resolvedTargetWalletId,
    required this.amount,
    this.notes = 'Swap/Pindah Saldo',
    required this.resolvedDate,
  });

  ParsedTransferItem copyWith({
    String? sourceWalletHint,
    String? targetWalletHint,
    String? resolvedSourceWalletId,
    String? resolvedTargetWalletId,
    double? amount,
    String? notes,
    DateTime? resolvedDate,
  }) {
    return ParsedTransferItem(
      sourceWalletHint: sourceWalletHint ?? this.sourceWalletHint,
      targetWalletHint: targetWalletHint ?? this.targetWalletHint,
      resolvedSourceWalletId:
          resolvedSourceWalletId ?? this.resolvedSourceWalletId,
      resolvedTargetWalletId:
          resolvedTargetWalletId ?? this.resolvedTargetWalletId,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
      resolvedDate: resolvedDate ?? this.resolvedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sourceWalletHint': sourceWalletHint,
      'targetWalletHint': targetWalletHint,
      'resolvedSourceWalletId': resolvedSourceWalletId,
      'resolvedTargetWalletId': resolvedTargetWalletId,
      'amount': amount,
      'notes': notes,
      'resolvedDate': resolvedDate.toIso8601String(),
    };
  }

  factory ParsedTransferItem.fromJson(Map<String, dynamic> json) {
    return ParsedTransferItem(
      sourceWalletHint: json['sourceWalletHint'] as String?,
      targetWalletHint: json['targetWalletHint'] as String?,
      resolvedSourceWalletId: json['resolvedSourceWalletId'] as String?,
      resolvedTargetWalletId: json['resolvedTargetWalletId'] as String?,
      amount: _asDouble(json['amount']) ?? 0.0,
      notes: (json['notes'] as String?) ?? 'Swap/Pindah Saldo',
      resolvedDate:
          DateTime.tryParse((json['resolvedDate'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ParsedTransactionMutation {
  final bool isDelete;
  final String? targetTransactionId;
  final String targetSummary;
  final TransactionType? targetType;
  final double? originalAmount;
  final String? originalNotes;
  final String? originalWalletId;
  final String? originalTargetWalletId;
  final String? originalCategoryId;
  final DateTime? originalDate;
  final double? newAmount;
  final String? newNotes;
  final String? newCategoryHint;
  final String? newWalletHint;
  final String? resolvedWalletId;
  final String? resolvedCategoryId;
  final DateTime? newDate;

  const ParsedTransactionMutation({
    required this.isDelete,
    this.targetTransactionId,
    required this.targetSummary,
    this.targetType,
    this.originalAmount,
    this.originalNotes,
    this.originalWalletId,
    this.originalTargetWalletId,
    this.originalCategoryId,
    this.originalDate,
    this.newAmount,
    this.newNotes,
    this.newCategoryHint,
    this.newWalletHint,
    this.resolvedWalletId,
    this.resolvedCategoryId,
    this.newDate,
  });

  ParsedTransactionMutation copyWith({
    bool? isDelete,
    String? targetTransactionId,
    String? targetSummary,
    TransactionType? targetType,
    double? originalAmount,
    String? originalNotes,
    String? originalWalletId,
    String? originalTargetWalletId,
    String? originalCategoryId,
    DateTime? originalDate,
    double? newAmount,
    String? newNotes,
    String? newCategoryHint,
    String? newWalletHint,
    String? resolvedWalletId,
    String? resolvedCategoryId,
    DateTime? newDate,
  }) {
    return ParsedTransactionMutation(
      isDelete: isDelete ?? this.isDelete,
      targetTransactionId: targetTransactionId ?? this.targetTransactionId,
      targetSummary: targetSummary ?? this.targetSummary,
      targetType: targetType ?? this.targetType,
      originalAmount: originalAmount ?? this.originalAmount,
      originalNotes: originalNotes ?? this.originalNotes,
      originalWalletId: originalWalletId ?? this.originalWalletId,
      originalTargetWalletId:
          originalTargetWalletId ?? this.originalTargetWalletId,
      originalCategoryId: originalCategoryId ?? this.originalCategoryId,
      originalDate: originalDate ?? this.originalDate,
      newAmount: newAmount ?? this.newAmount,
      newNotes: newNotes ?? this.newNotes,
      newCategoryHint: newCategoryHint ?? this.newCategoryHint,
      newWalletHint: newWalletHint ?? this.newWalletHint,
      resolvedWalletId: resolvedWalletId ?? this.resolvedWalletId,
      resolvedCategoryId: resolvedCategoryId ?? this.resolvedCategoryId,
      newDate: newDate ?? this.newDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'isDelete': isDelete,
      'targetTransactionId': targetTransactionId,
      'targetSummary': targetSummary,
      'targetType': targetType?.value,
      'originalAmount': originalAmount,
      'originalNotes': originalNotes,
      'originalWalletId': originalWalletId,
      'originalTargetWalletId': originalTargetWalletId,
      'originalCategoryId': originalCategoryId,
      'originalDate': originalDate?.toIso8601String(),
      'newAmount': newAmount,
      'newNotes': newNotes,
      'newCategoryHint': newCategoryHint,
      'newWalletHint': newWalletHint,
      'resolvedWalletId': resolvedWalletId,
      'resolvedCategoryId': resolvedCategoryId,
      'newDate': newDate?.toIso8601String(),
    };
  }

  factory ParsedTransactionMutation.fromJson(Map<String, dynamic> json) {
    final rawType = json['targetType'] as String?;
    return ParsedTransactionMutation(
      isDelete: json['isDelete'] as bool? ?? false,
      targetTransactionId: json['targetTransactionId'] as String?,
      targetSummary: (json['targetSummary'] as String?) ?? '',
      targetType: rawType != null ? TransactionType.fromString(rawType) : null,
      originalAmount: _asDouble(json['originalAmount']),
      originalNotes: json['originalNotes'] as String?,
      originalWalletId: json['originalWalletId'] as String?,
      originalTargetWalletId: json['originalTargetWalletId'] as String?,
      originalCategoryId: json['originalCategoryId'] as String?,
      originalDate: DateTime.tryParse((json['originalDate'] as String?) ?? ''),
      newAmount: _asDouble(json['newAmount']),
      newNotes: json['newNotes'] as String?,
      newCategoryHint: json['newCategoryHint'] as String?,
      newWalletHint: json['newWalletHint'] as String?,
      resolvedWalletId: json['resolvedWalletId'] as String?,
      resolvedCategoryId: json['resolvedCategoryId'] as String?,
      newDate: DateTime.tryParse((json['newDate'] as String?) ?? ''),
    );
  }
}

class FinancialQueryParam {
  final String? metric;
  final String? category;
  final String? period;
  final String? wallet;
  final String? startDate;
  final String? endDate;
  final String? keyword;
  final bool needsLocalQuery;

  const FinancialQueryParam({
    this.metric,
    this.category,
    this.period,
    this.wallet,
    this.startDate,
    this.endDate,
    this.keyword,
    this.needsLocalQuery = false,
  });

  factory FinancialQueryParam.fromJson(Map<String, dynamic> json) {
    return FinancialQueryParam(
      metric: json['metric'] as String?,
      category: json['category'] as String?,
      period: json['period'] as String?,
      wallet: json['wallet'] as String?,
      startDate: json['start_date'] as String? ?? json['startDate'] as String?,
      endDate: json['end_date'] as String? ?? json['endDate'] as String?,
      keyword: json['keyword'] as String?,
      needsLocalQuery:
          json['needs_local_query'] as bool? ??
          json['needsLocalQuery'] as bool? ??
          false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'metric': metric,
      'category': category,
      'period': period,
      'wallet': wallet,
      'start_date': startDate,
      'end_date': endDate,
      'keyword': keyword,
      'needs_local_query': needsLocalQuery,
    };
  }
}

class ParsedReminderDraft {
  final String reminderType; // scheduled_bill | spending_limit | low_balance
  final String title;
  final double amount;
  final String frequency; // daily | weekly | monthly
  final String? categoryHint;
  final String? walletHint;
  final String? resolvedCategoryId;
  final String? resolvedCategoryName;
  final String? resolvedWalletId;
  final String? resolvedWalletName;
  final DateTime resolvedScheduledAt;

  const ParsedReminderDraft({
    required this.reminderType,
    required this.title,
    required this.amount,
    this.frequency = 'monthly',
    this.categoryHint,
    this.walletHint,
    this.resolvedCategoryId,
    this.resolvedCategoryName,
    this.resolvedWalletId,
    this.resolvedWalletName,
    required this.resolvedScheduledAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'reminderType': reminderType,
      'title': title,
      'amount': amount,
      'frequency': frequency,
      'categoryHint': categoryHint,
      'walletHint': walletHint,
      'resolvedCategoryId': resolvedCategoryId,
      'resolvedCategoryName': resolvedCategoryName,
      'resolvedWalletId': resolvedWalletId,
      'resolvedWalletName': resolvedWalletName,
      'resolvedScheduledAt': resolvedScheduledAt.toIso8601String(),
    };
  }

  factory ParsedReminderDraft.fromJson(Map<String, dynamic> json) {
    return ParsedReminderDraft(
      reminderType: (json['reminderType'] as String?) ?? 'scheduled_bill',
      title: (json['title'] as String?) ?? 'Pengingat Keuangan',
      amount: _asDouble(json['amount']) ?? 0.0,
      frequency: (json['frequency'] as String?) ?? 'monthly',
      categoryHint: json['categoryHint'] as String?,
      walletHint: json['walletHint'] as String?,
      resolvedCategoryId: json['resolvedCategoryId'] as String?,
      resolvedCategoryName: json['resolvedCategoryName'] as String?,
      resolvedWalletId: json['resolvedWalletId'] as String?,
      resolvedWalletName: json['resolvedWalletName'] as String?,
      resolvedScheduledAt:
          DateTime.tryParse((json['resolvedScheduledAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ParsedWalletAction {
  final String action; // create | edit | delete
  final String? walletHint;
  final String? resolvedWalletId;
  final String? resolvedWalletName;
  final String? name;
  final String? type;
  final double? balance;
  final bool? isDefault;

  const ParsedWalletAction({
    required this.action,
    this.walletHint,
    this.resolvedWalletId,
    this.resolvedWalletName,
    this.name,
    this.type,
    this.balance,
    this.isDefault,
  });

  Map<String, dynamic> toJson() {
    return {
      'action': action,
      'walletHint': walletHint,
      'resolvedWalletId': resolvedWalletId,
      'resolvedWalletName': resolvedWalletName,
      'name': name,
      'type': type,
      'balance': balance,
      'isDefault': isDefault,
    };
  }

  factory ParsedWalletAction.fromJson(Map<String, dynamic> json) {
    return ParsedWalletAction(
      action: (json['action'] as String?) ?? 'create',
      walletHint: json['walletHint'] as String?,
      resolvedWalletId: json['resolvedWalletId'] as String?,
      resolvedWalletName: json['resolvedWalletName'] as String?,
      name: json['name'] as String?,
      type: json['type'] as String?,
      balance: _asDouble(json['balance']),
      isDefault: json['isDefault'] as bool? ?? json['is_default'] as bool?,
    );
  }
}

class ParsedCategoryAction {
  final String action; // create | edit | delete
  final String target; // category | rule
  final String type; // expense | income
  final String? categoryHint;
  final String? resolvedCategoryId;
  final String? ruleHint;
  final String? resolvedRuleId;
  final String? name;
  final String? label;
  final double nominal;
  final String period;

  const ParsedCategoryAction({
    required this.action,
    required this.target,
    required this.type,
    this.categoryHint,
    this.resolvedCategoryId,
    this.ruleHint,
    this.resolvedRuleId,
    this.name,
    this.label,
    this.nominal = 0,
    this.period = 'monthly',
  });

  Map<String, dynamic> toJson() {
    return {
      'action': action,
      'target': target,
      'type': type,
      'category_hint': categoryHint,
      'resolvedCategoryId': resolvedCategoryId,
      'rule_hint': ruleHint,
      'resolvedRuleId': resolvedRuleId,
      'name': name,
      'label': label,
      'nominal': nominal,
      'period': period,
    };
  }

  factory ParsedCategoryAction.fromJson(Map<String, dynamic> json) {
    return ParsedCategoryAction(
      action: (json['action'] as String? ?? 'create').trim().toLowerCase(),
      target: (json['target'] as String? ?? 'rule').trim().toLowerCase(),
      type: (json['type'] as String? ?? 'expense').trim().toLowerCase(),
      categoryHint:
          json['category_hint'] as String? ?? json['categoryHint'] as String?,
      resolvedCategoryId: json['resolvedCategoryId'] as String?,
      ruleHint: json['rule_hint'] as String? ?? json['ruleHint'] as String?,
      resolvedRuleId: json['resolvedRuleId'] as String?,
      name: json['name'] as String?,
      label: json['label'] as String?,
      nominal: _asDouble(json['nominal']) ?? 0,
      period: (json['period'] as String? ?? 'monthly').trim().toLowerCase(),
    );
  }
}

class ParsedVoiceResult {
  final String rawTranscript;
  final VoiceIntent intent;
  final List<ParsedTransactionItem> transactions;
  final String? conversationalResponse;
  final FinancialQueryParam? queryParameters;
  final ParsedTransferItem? transfer;
  final ParsedTransactionMutation? mutation;
  final ParsedReminderDraft? reminder;
  final ParsedWalletAction? walletAction;
  final ParsedCategoryAction? categoryAction;
  final AiVisualCardData? visualCard;
  final List<String> suggestedFollowups;
  final String? quotaRequestId;

  const ParsedVoiceResult({
    required this.rawTranscript,
    required this.intent,
    this.transactions = const [],
    this.conversationalResponse,
    this.queryParameters,
    this.transfer,
    this.mutation,
    this.reminder,
    this.walletAction,
    this.categoryAction,
    this.visualCard,
    this.suggestedFollowups = const [],
    this.quotaRequestId,
  });

  ParsedVoiceResult copyWith({
    String? rawTranscript,
    VoiceIntent? intent,
    List<ParsedTransactionItem>? transactions,
    String? conversationalResponse,
    FinancialQueryParam? queryParameters,
    ParsedTransferItem? transfer,
    ParsedTransactionMutation? mutation,
    ParsedReminderDraft? reminder,
    ParsedWalletAction? walletAction,
    ParsedCategoryAction? categoryAction,
    AiVisualCardData? visualCard,
    List<String>? suggestedFollowups,
    String? quotaRequestId,
  }) {
    return ParsedVoiceResult(
      rawTranscript: rawTranscript ?? this.rawTranscript,
      intent: intent ?? this.intent,
      transactions: transactions ?? this.transactions,
      conversationalResponse:
          conversationalResponse ?? this.conversationalResponse,
      queryParameters: queryParameters ?? this.queryParameters,
      transfer: transfer ?? this.transfer,
      mutation: mutation ?? this.mutation,
      reminder: reminder ?? this.reminder,
      walletAction: walletAction ?? this.walletAction,
      categoryAction: categoryAction ?? this.categoryAction,
      visualCard: visualCard ?? this.visualCard,
      suggestedFollowups: suggestedFollowups ?? this.suggestedFollowups,
      quotaRequestId: quotaRequestId ?? this.quotaRequestId,
    );
  }
}
