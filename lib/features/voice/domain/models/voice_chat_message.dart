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
  final ParsedReminderDraft? reminder;
  final ParsedWalletAction? walletAction;
  final ParsedCategoryAction? categoryAction;
  final AiVisualCardData? visualCard;
  final List<String> suggestedFollowups;
  final bool isKeyMissing;
  final bool isSaved;
  final bool isCancelled;
  final DateTime createdAt;

  VoiceChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.isVoice = false,
    this.isTyping = false,
    this.intent,
    this.transactions = const [],
    this.transfer,
    this.mutation,
    this.reminder,
    this.walletAction,
    this.categoryAction,
    this.visualCard,
    this.suggestedFollowups = const [],
    this.isKeyMissing = false,
    this.isSaved = false,
    this.isCancelled = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory VoiceChatMessage.fromParsedVoiceResult(
    ParsedVoiceResult result, {
    required String id,
  }) {
    switch (result.intent) {
      case VoiceIntent.financialQuery:
      case VoiceIntent.financialAdvice:
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: result.intent,
          text: result.conversationalResponse ??
              'Tidak ada data keuangan yang ditemukan untuk pertanyaan tersebut.',
          visualCard: result.visualCard,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.transferWallet:
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: VoiceIntent.transferWallet,
          text: result.conversationalResponse ??
              'Berikut konfirmasi Swap/Pindah saldo antar dompet:',
          transfer: result.transfer,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.editTransaction:
      case VoiceIntent.deleteTransaction:
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: result.intent,
          text: result.conversationalResponse ??
              (result.intent == VoiceIntent.deleteTransaction
                  ? 'Pastikan transaksi di bawah ini benar sebelum dihapus:'
                  : 'Periksa perubahan transaksi berikut sebelum diterapkan:'),
          mutation: result.mutation,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.createReminder:
      case VoiceIntent.editReminder:
      case VoiceIntent.deleteReminder:
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: result.intent,
          text: result.conversationalResponse ??
              'Siap! Periksa detail pengingat berikut sebelum diaktifkan:',
          reminder: result.reminder,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.manageCategory:
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: result.intent,
          text: result.conversationalResponse ??
              'Periksa perubahan kategori berikut sebelum diterapkan:',
          categoryAction: result.categoryAction,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.createWallet:
      case VoiceIntent.editWallet:
      case VoiceIntent.deleteWallet:
        final actionLabel = switch (result.intent) {
          VoiceIntent.createWallet => 'tambah',
          VoiceIntent.editWallet => 'ubah',
          _ => 'hapus',
        };
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: result.intent,
          text: result.conversationalResponse ??
              'Periksa aksi $actionLabel dompet berikut sebelum dikonfirmasi:',
          walletAction: result.walletAction,
          categoryAction: result.categoryAction,
          suggestedFollowups: result.suggestedFollowups,
        );
      case VoiceIntent.recordTransaction:
      case VoiceIntent.unknown:
        final items = List<ParsedTransactionItem>.from(result.transactions);
        final summaryText = (result.conversationalResponse != null &&
                result.conversationalResponse!.trim().isNotEmpty)
            ? result.conversationalResponse!
            : (items.isEmpty
                ? 'Belum ada transaksi yang terdeteksi. Coba sebutkan nominal dan keterangannya, ya!'
                : 'Aku mendeteksi ${items.length} transaksi. Ketuk item jika ingin mengubah detailnya:');
        return VoiceChatMessage(
          id: id,
          role: VoiceChatRole.ai,
          intent: items.isNotEmpty ? VoiceIntent.recordTransaction : result.intent,
          text: summaryText,
          transactions: items,
          visualCard: result.visualCard,
          suggestedFollowups: result.suggestedFollowups,
        );
    }
  }

  VoiceChatMessage copyWith({
    String? text,
    bool? isVoice,
    bool? isTyping,
    VoiceIntent? intent,
    List<ParsedTransactionItem>? transactions,
    ParsedTransferItem? transfer,
    ParsedTransactionMutation? mutation,
    ParsedReminderDraft? reminder,
    ParsedWalletAction? walletAction,
    ParsedCategoryAction? categoryAction,
    AiVisualCardData? visualCard,
    List<String>? suggestedFollowups,
    bool? isKeyMissing,
    bool? isSaved,
    bool? isCancelled,
    DateTime? createdAt,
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
      reminder: reminder ?? this.reminder,
      walletAction: walletAction ?? this.walletAction,
      categoryAction: categoryAction ?? this.categoryAction,
      visualCard: visualCard ?? this.visualCard,
      suggestedFollowups: suggestedFollowups ?? this.suggestedFollowups,
      isKeyMissing: isKeyMissing ?? this.isKeyMissing,
      isSaved: isSaved ?? this.isSaved,
      isCancelled: isCancelled ?? this.isCancelled,
      createdAt: createdAt ?? this.createdAt,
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
      'createdAt': createdAt.toIso8601String(),
      'transactions': transactions.map(_transactionToJson).toList(),
      'transfer': transfer?.toJson(),
      'mutation': mutation?.toJson(),
      'reminder': reminder?.toJson(),
      'walletAction': walletAction?.toJson(),
      'categoryAction': categoryAction?.toJson(),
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
    final rawReminder = json['reminder'];
    final rawWalletAction = json['walletAction'];
    final rawCategoryAction = json['categoryAction'];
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
      reminder:
          rawReminder is Map<String, dynamic> ? ParsedReminderDraft.fromJson(rawReminder) : null,
      walletAction: rawWalletAction is Map<String, dynamic>
          ? ParsedWalletAction.fromJson(rawWalletAction)
          : null,
      categoryAction: rawCategoryAction is Map<String, dynamic>
          ? ParsedCategoryAction.fromJson(rawCategoryAction)
          : null,
      visualCard: rawCard is Map<String, dynamic> ? AiVisualCardData.fromJson(rawCard) : null,
      suggestedFollowups: rawFollowups.whereType<String>().toList(),
      isKeyMissing: json['isKeyMissing'] as bool? ?? false,
      isSaved: json['isSaved'] as bool? ?? false,
      isCancelled: json['isCancelled'] as bool? ?? false,
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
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
