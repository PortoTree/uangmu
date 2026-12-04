import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'parsed_voice_result.dart';

enum VoiceChatRole { user, ai, error }

class VoiceChatMessage {
  final String id;
  final VoiceChatRole role;
  final String text;
  final bool isVoice;
  final bool isTyping;
  final VoiceIntent? intent;
  final List<ParsedTransactionItem> transactions;
  final ParsedTransferItem? transfer;
  final ParsedTransactionMutation? mutation;
  final AiVisualCardData? visualCard;
  final List<String> suggestedFollowups;
  final bool isKeyMissing;
  final bool isSaved;
  final bool isCancelled;

  const VoiceChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.isVoice = false,
    this.isTyping = false,
    this.intent,
    this.transactions = const [],
    this.transfer,
    this.mutation,
    this.visualCard,
    this.suggestedFollowups = const [],
    this.isKeyMissing = false,
    this.isSaved = false,
    this.isCancelled = false,
  });

  VoiceChatMessage copyWith({
    String? text,
    bool? isVoice,
    bool? isTyping,
    VoiceIntent? intent,
    List<ParsedTransactionItem>? transactions,
    ParsedTransferItem? transfer,
    ParsedTransactionMutation? mutation,
    AiVisualCardData? visualCard,
    List<String>? suggestedFollowups,
    bool? isKeyMissing,
    bool? isSaved,
    bool? isCancelled,
  }) {
    return VoiceChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      isVoice: isVoice ?? this.isVoice,
      isTyping: isTyping ?? this.isTyping,
      intent: intent ?? this.intent,
      transactions: transactions ?? this.transactions,
      transfer: transfer ?? this.transfer,
      mutation: mutation ?? this.mutation,
      visualCard: visualCard ?? this.visualCard,
      suggestedFollowups: suggestedFollowups ?? this.suggestedFollowups,
      isKeyMissing: isKeyMissing ?? this.isKeyMissing,
      isSaved: isSaved ?? this.isSaved,
      isCancelled: isCancelled ?? this.isCancelled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role.name,
      'text': text,
      'isVoice': isVoice,
      'intent': intent?.name,
      'isKeyMissing': isKeyMissing,
      'isSaved': isSaved,
      'isCancelled': isCancelled,
      'transactions': transactions.map(_transactionToJson).toList(),
      'transfer': transfer?.toJson(),
      'mutation': mutation?.toJson(),
      'visualCard': visualCard?.toJson(),
      'suggestedFollowups': suggestedFollowups,
    };
  }

  factory VoiceChatMessage.fromJson(Map<String, dynamic> json) {
    final rawRole = json['role'] as String?;
    final role = VoiceChatRole.values.firstWhere(
      (r) => r.name == rawRole,
      orElse: () => VoiceChatRole.ai,
    );

    final rawIntent = json['intent'] as String?;
    VoiceIntent? intent;
    if (rawIntent != null) {
      intent = VoiceIntent.values.firstWhere(
        (i) => i.name == rawIntent,
        orElse: () => VoiceIntent.unknown,
      );
    }

    final rawTxList = json['transactions'] as List<dynamic>? ?? const [];
    final parsedTransactions = rawTxList
        .whereType<Map<String, dynamic>>()
        .map(_transactionFromJson)
        .toList();

    final rawTransfer = json['transfer'];
    final rawMutation = json['mutation'];
    final rawCard = json['visualCard'];
    final rawFollowups = json['suggestedFollowups'] as List<dynamic>? ?? const [];

    return VoiceChatMessage(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      role: role,
      text: (json['text'] as String?) ?? '',
      isVoice: json['isVoice'] as bool? ?? false,
      intent: intent,
      transactions: parsedTransactions,
      transfer: rawTransfer is Map<String, dynamic> ? ParsedTransferItem.fromJson(rawTransfer) : null,
      mutation:
          rawMutation is Map<String, dynamic> ? ParsedTransactionMutation.fromJson(rawMutation) : null,
      visualCard: rawCard is Map<String, dynamic> ? AiVisualCardData.fromJson(rawCard) : null,
      suggestedFollowups: rawFollowups.whereType<String>().toList(),
      isKeyMissing: json['isKeyMissing'] as bool? ?? false,
      isSaved: json['isSaved'] as bool? ?? false,
      isCancelled: json['isCancelled'] as bool? ?? false,
    );
  }

  static Map<String, dynamic> _transactionToJson(ParsedTransactionItem item) {
    return {
      'type': item.type.value,
      'amount': item.amount,
      'notes': item.notes,
      'categoryHint': item.categoryHint,
      'walletHint': item.walletHint,
      'relativeDate': item.relativeDate,
      'resolvedWalletId': item.resolvedWalletId,
      'resolvedCategoryId': item.resolvedCategoryId,
      'resolvedDate': item.resolvedDate.toIso8601String(),
    };
  }

  static ParsedTransactionItem _transactionFromJson(Map<String, dynamic> json) {
    return ParsedTransactionItem(
      type: TransactionType.fromString((json['type'] as String?) ?? 'expense'),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      notes: (json['notes'] as String?) ?? '',
      categoryHint: json['categoryHint'] as String?,
      walletHint: json['walletHint'] as String?,
      relativeDate: json['relativeDate'] as String?,
      resolvedWalletId: json['resolvedWalletId'] as String?,
      resolvedCategoryId: json['resolvedCategoryId'] as String?,
      resolvedDate: DateTime.tryParse((json['resolvedDate'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}
