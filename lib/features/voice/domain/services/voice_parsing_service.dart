import 'dart:convert';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import '../models/parsed_voice_result.dart';
import '../models/voice_parsing_context.dart';

double? _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

class VoiceParsingService {
  ParsedVoiceResult parseNluResponse(
    String rawJsonString, {
    required VoiceParsingContext context,
    String rawTranscript = '',
  }) {
    final now = context.referenceDate ?? DateTime.now();

    try {
      final cleanedJson = _extractJsonBlock(rawJsonString);
      final dynamic decoded = jsonDecode(cleanedJson);

      if (decoded is! Map<String, dynamic>) {
        return ParsedVoiceResult(
          rawTranscript: rawTranscript,
          intent: VoiceIntent.unknown,
        );
      }

      final effectiveTranscript = (decoded['raw_transcript'] as String?)?.isNotEmpty == true
          ? decoded['raw_transcript'] as String
          : rawTranscript;

      final visualCard = decoded['visual_card'] is Map<String, dynamic>
          ? AiVisualCardData.fromJson(decoded['visual_card'] as Map<String, dynamic>)
          : null;
      final followups = _parseFollowups(decoded['suggested_followups']);
      final conversationalResponse = decoded['conversational_response'] as String?;

      final intentStr = (decoded['intent'] as String? ?? '').trim().toLowerCase();
      switch (intentStr) {
        case 'financial_query':
          final queryParams = decoded['query_parameters'] is Map<String, dynamic>
              ? FinancialQueryParam.fromJson(decoded['query_parameters'] as Map<String, dynamic>)
              : null;
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.financialQuery,
            conversationalResponse: conversationalResponse,
            queryParameters: queryParams,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        case 'financial_advice':
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.financialAdvice,
            conversationalResponse: conversationalResponse,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        case 'transfer_wallet':
          final transferMap = decoded['transfer'] is Map<String, dynamic>
              ? decoded['transfer'] as Map<String, dynamic>
              : decoded;
          final transfer = _parseTransferItem(transferMap, context.wallets, now);
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.transferWallet,
            conversationalResponse: conversationalResponse,
            transfer: transfer,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        case 'edit_transaction':
        case 'delete_transaction':
          final isDelete = intentStr == 'delete_transaction';
          final mutationMap = decoded['mutation'] is Map<String, dynamic>
              ? decoded['mutation'] as Map<String, dynamic>
              : decoded;
          final mutation = _parseTransactionMutation(
            mutationMap,
            isDelete: isDelete,
            context: context,
            referenceDate: now,
          );
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: isDelete ? VoiceIntent.deleteTransaction : VoiceIntent.editTransaction,
            conversationalResponse: conversationalResponse,
            mutation: mutation,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        case 'create_reminder':
          final reminderMap = decoded['reminder'] is Map<String, dynamic>
              ? decoded['reminder'] as Map<String, dynamic>
              : decoded;
          final reminder = _parseReminderDraft(reminderMap, context, now);
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.createReminder,
            conversationalResponse: conversationalResponse,
            reminder: reminder,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        case 'record_transaction':
          final rawTxList = decoded['transactions'];
          final List<ParsedTransactionItem> items = [];

          if (rawTxList is List) {
            for (final item in rawTxList) {
              if (item is Map<String, dynamic>) {
                items.add(_parseTransactionItem(item, context.wallets, context.categories, now));
              }
            }
          } else if (decoded['transaction'] is Map<String, dynamic>) {
            items.add(
              _parseTransactionItem(
                decoded['transaction'] as Map<String, dynamic>,
                context.wallets,
                context.categories,
                now,
              ),
            );
          }

          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.recordTransaction,
            transactions: items,
            conversationalResponse: conversationalResponse,
            visualCard: visualCard,
            suggestedFollowups: followups,
          );

        default:
          return ParsedVoiceResult(
            rawTranscript: effectiveTranscript,
            intent: VoiceIntent.unknown,
            conversationalResponse: conversationalResponse,
          );
      }
    } catch (_) {
      return ParsedVoiceResult(
        rawTranscript: rawTranscript,
        intent: VoiceIntent.unknown,
      );
    }
  }

  List<String> _parseFollowups(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();
  }

  ParsedReminderDraft _parseReminderDraft(
    Map<String, dynamic> json,
    VoiceParsingContext context,
    DateTime referenceDate,
  ) {
    final rawType = (json['reminder_type'] ?? json['reminderType'] ?? 'scheduled_bill')
        .toString()
        .trim()
        .toLowerCase();
    final reminderType = switch (rawType) {
      'spending_limit' || 'budget' || 'limit' => 'spending_limit',
      'low_balance' || 'balance' || 'saldo' => 'low_balance',
      _ => 'scheduled_bill',
    };

    final rawFreq = (json['frequency'] ?? 'monthly').toString().trim().toLowerCase();
    final frequency = switch (rawFreq) {
      'daily' || 'harian' => 'daily',
      'weekly' || 'mingguan' => 'weekly',
      _ => 'monthly',
    };

    final titleRaw = (json['title'] as String? ?? '').trim();
    final amount = _asDouble(json['amount']) ?? 0.0;
    final categoryHint = (json['category_hint'] ?? json['categoryHint']) as String?;
    final walletHint = (json['wallet_hint'] ?? json['walletHint']) as String?;
    final relDate = (json['relative_date'] ?? json['relativeDate']) as String?;
    final timeStr = (json['time'] as String? ?? '').trim();

    String? resolvedCatId;
    String? resolvedCatName;
    if (categoryHint != null && categoryHint.trim().isNotEmpty) {
      final candidateId = _resolveCategoryId(categoryHint, 'expense', context.categories);
      final matched = context.categories.where((c) => c.id == candidateId).firstOrNull;
      if (matched != null && matched.id != 'cat_lainnya') {
        resolvedCatId = matched.id;
        resolvedCatName = matched.name;
      }
    }

    String? resolvedWalletId;
    String? resolvedWalletName;
    if (walletHint != null && walletHint.trim().isNotEmpty) {
      resolvedWalletId = _resolveWalletIdOrNull(walletHint, context.wallets);
      resolvedWalletName =
          context.wallets.where((w) => w.id == resolvedWalletId).firstOrNull?.name;
    }

    var scheduledAt = _resolveDate(relDate, referenceDate);
    final timeParts = timeStr.split(RegExp(r'[:.]'));
    if (timeParts.length >= 2) {
      final h = int.tryParse(timeParts[0]) ?? 9;
      final m = int.tryParse(timeParts[1]) ?? 0;
      scheduledAt = DateTime(
        scheduledAt.year,
        scheduledAt.month,
        scheduledAt.day,
        h.clamp(0, 23),
        m.clamp(0, 59),
      );
    } else {
      scheduledAt = DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day, 9, 0);
    }

    return ParsedReminderDraft(
      reminderType: reminderType,
      title: titleRaw.isNotEmpty
          ? titleRaw
          : switch (reminderType) {
              'spending_limit' => 'Batas Pengeluaran',
              'low_balance' => 'Peringatan Saldo Minimum',
              _ => 'Pengingat Tagihan',
            },
      amount: amount,
      frequency: frequency,
      categoryHint: categoryHint,
      walletHint: walletHint,
      resolvedCategoryId: resolvedCatId,
      resolvedCategoryName: resolvedCatName,
      resolvedWalletId: resolvedWalletId,
      resolvedWalletName: resolvedWalletName,
      resolvedScheduledAt: scheduledAt,
    );
  }

  ParsedTransferItem _parseTransferItem(
    Map<String, dynamic> json,
    List<WalletModel> wallets,
    DateTime referenceDate,
  ) {
    final sourceHint = (json['source_wallet_hint'] ?? json['sourceWalletHint']) as String?;
    final targetHint = (json['target_wallet_hint'] ?? json['targetWalletHint']) as String?;
    final notesRaw = (json['notes'] as String? ?? '').trim();
    final relativeDateStr = (json['relative_date'] ?? json['relativeDate']) as String?;

    final sourceId = _resolveWalletId(sourceHint, wallets);
    String? targetId = _resolveWalletIdOrNull(targetHint, wallets);
    if (targetId == null || targetId == sourceId) {
      targetId = wallets.where((w) => w.id != sourceId).firstOrNull?.id ?? sourceId;
    }

    return ParsedTransferItem(
      sourceWalletHint: sourceHint,
      targetWalletHint: targetHint,
      resolvedSourceWalletId: sourceId,
      resolvedTargetWalletId: targetId,
      amount: _asDouble(json['amount']) ?? 0.0,
      notes: notesRaw.isNotEmpty ? notesRaw : 'Swap/Pindah Saldo',
      resolvedDate: _resolveDate(relativeDateStr, referenceDate),
    );
  }

  ParsedTransactionMutation _parseTransactionMutation(
    Map<String, dynamic> json, {
    required bool isDelete,
    required VoiceParsingContext context,
    required DateTime referenceDate,
  }) {
    final targetId = (json['target_transaction_id'] ?? json['targetTransactionId'])?.toString();
    final targetSummaryRaw =
        (json['target_summary'] ?? json['targetSummary'] ?? json['keyword'] ?? '').toString().trim();
    final targetTx = _resolveTargetTransaction(
      targetId: targetId,
      targetSummary: targetSummaryRaw,
      recentTransactions: context.recentTransactions,
    );

    final newAmount = _asDouble(json['new_amount'] ?? json['newAmount']);
    final newNotesRaw = (json['new_notes'] ?? json['newNotes']) as String?;
    final newCategoryHint = (json['new_category_hint'] ?? json['newCategoryHint']) as String?;
    final newWalletHint = (json['new_wallet_hint'] ?? json['newWalletHint']) as String?;
    final relativeDateStr = (json['new_relative_date'] ?? json['relative_date']) as String?;

    final resolvedWalletId = newWalletHint != null
        ? _resolveWalletId(newWalletHint, context.wallets)
        : targetTx?.walletId;

    final effectiveType = targetTx != null
        ? TransactionType.fromString(targetTx.type)
        : TransactionType.expense;

    final resolvedCategoryId = newCategoryHint != null
        ? _resolveCategoryId(newCategoryHint, effectiveType.value, context.categories)
        : targetTx?.categoryId;

    final newDate = relativeDateStr != null && relativeDateStr.isNotEmpty
        ? _resolveDate(relativeDateStr, referenceDate)
        : null;

    final resolvedSummary = targetSummaryRaw.isNotEmpty
        ? targetSummaryRaw
        : (targetTx != null
            ? '${targetTx.notes?.isNotEmpty == true ? targetTx.notes! : (targetTx.category?.name ?? "Transaksi")} (${targetTx.amount.toInt()})'
            : 'Transaksi');

    return ParsedTransactionMutation(
      isDelete: isDelete,
      targetTransactionId: targetTx?.id,
      targetSummary: resolvedSummary,
      targetType: targetTx != null ? TransactionType.fromString(targetTx.type) : null,
      originalAmount: targetTx?.amount,
      originalNotes: targetTx?.notes,
      originalWalletId: targetTx?.walletId,
      originalTargetWalletId: targetTx?.targetWalletId,
      originalCategoryId: targetTx?.categoryId,
      originalDate: targetTx?.transactionDate,
      newAmount: newAmount,
      newNotes: newNotesRaw?.trim().isNotEmpty == true ? newNotesRaw!.trim() : null,
      newCategoryHint: newCategoryHint,
      newWalletHint: newWalletHint,
      resolvedWalletId: resolvedWalletId,
      resolvedCategoryId: resolvedCategoryId,
      newDate: newDate,
    );
  }

  TransactionModel? _resolveTargetTransaction({
    String? targetId,
    required String targetSummary,
    required List<TransactionModel> recentTransactions,
  }) {
    if (recentTransactions.isEmpty) return null;

    if (targetId != null && targetId.trim().isNotEmpty) {
      final exact = recentTransactions.where((t) => t.id == targetId.trim()).firstOrNull;
      if (exact != null) return exact;
    }

    final normalized = targetSummary.trim().toLowerCase();
    if (normalized.isNotEmpty) {
      for (final tx in recentTransactions) {
        final notes = tx.notes?.toLowerCase() ?? '';
        final cat = tx.category?.name.toLowerCase() ?? '';
        final wallet = tx.wallet?.name.toLowerCase() ?? '';
        if (notes.contains(normalized) ||
            cat.contains(normalized) ||
            wallet.contains(normalized)) {
          return tx;
        }
      }

      final tokens = normalized
          .split(RegExp(r'\s+'))
          .where((t) => t.length >= 3 && t != 'yang' && t != 'barusan' && t != 'tadi')
          .toList();
      if (tokens.isNotEmpty) {
        for (final tx in recentTransactions) {
          final combined =
              '${tx.notes ?? ""} ${tx.category?.name ?? ""} ${tx.wallet?.name ?? ""}'
                  .toLowerCase();
          if (tokens.any((token) => combined.contains(token))) {
            return tx;
          }
        }
      }
    }

    if (normalized.isEmpty ||
        normalized.contains('barusan') ||
        normalized.contains('terakhir') ||
        normalized.contains('tadi')) {
      return recentTransactions.first;
    }

    return null;
  }

  ParsedTransactionItem _parseTransactionItem(
    Map<String, dynamic> json,
    List<WalletModel> wallets,
    List<CategoryModel> categories,
    DateTime referenceDate,
  ) {
    final typeStr = (json['type'] as String? ?? 'expense').toLowerCase();
    final type = TransactionType.fromString(typeStr);
    final amount = (json['amount'] as num?)?.toDouble() ?? 0.0;
    final notes = (json['notes'] as String? ?? '').trim();
    final categoryHint = json['category_hint'] as String?;
    final walletHint = json['wallet_hint'] as String?;
    final relativeDateStr = json['relative_date'] as String?;

    final resolvedWalletId = _resolveWalletId(walletHint, wallets);
    final resolvedCategoryId = _resolveCategoryId(categoryHint, type.name, categories);
    final resolvedDate = _resolveDate(relativeDateStr, referenceDate);

    return ParsedTransactionItem(
      type: type,
      amount: amount,
      notes: notes,
      categoryHint: categoryHint,
      walletHint: walletHint,
      relativeDate: relativeDateStr,
      resolvedWalletId: resolvedWalletId,
      resolvedCategoryId: resolvedCategoryId,
      resolvedDate: resolvedDate,
    );
  }

  String? _resolveWalletIdOrNull(String? hint, List<WalletModel> wallets) {
    if (wallets.isEmpty || hint == null || hint.trim().isEmpty) return null;
    final normalizedHint = hint.trim().toLowerCase();
    for (final w in wallets) {
      final wName = w.name.toLowerCase();
      if (wName == normalizedHint ||
          wName.contains(normalizedHint) ||
          normalizedHint.contains(wName)) {
        return w.id;
      }
    }
    return null;
  }

  String? _resolveWalletId(String? hint, List<WalletModel> wallets) {
    if (wallets.isEmpty) return null;

    final matched = _resolveWalletIdOrNull(hint, wallets);
    if (matched != null) return matched;

    final defaultWallet = wallets.firstWhere(
      (w) => w.isDefault,
      orElse: () => wallets.first,
    );
    return defaultWallet.id;
  }

  String? _resolveCategoryId(String? hint, String type, List<CategoryModel> categories) {
    final normalizedType = type == 'income' ? 'income' : 'expense';
    final filteredCats = categories.where((c) => c.type == normalizedType).toList();
    if (filteredCats.isEmpty) return null;

    if (hint != null && hint.trim().isNotEmpty) {
      final normalizedHint = hint.trim().toLowerCase();

      for (final c in filteredCats) {
        final cName = c.name.toLowerCase();
        if (cName == normalizedHint ||
            cName.contains(normalizedHint) ||
            normalizedHint.contains(cName)) {
          return c.id;
        }
      }

      final keywordMap = <String, List<String>>{
        'makanan': ['makan', 'minum', 'kopi', 'kafe', 'resto', 'snack', 'jajan'],
        'transportasi': ['transport', 'bensin', 'parkir', 'ojek', 'grab', 'gojek', 'tol', 'bbm'],
        'tagihan': ['listrik', 'pln', 'air', 'pdam', 'wifi', 'internet', 'pulsa', 'kuota'],
        'belanja': ['supermarket', 'mart', 'indomaret', 'alfamart', 'baju', 'pasar'],
        'hiburan': ['nonton', 'bioskop', 'game', 'netflix', 'spotify', 'liburan'],
        'kesehatan': ['obat', 'dokter', 'rumah sakit', 'klinik', 'apotek', 'vitamin'],
        'gaji': ['payroll', 'upah', 'salary'],
        'investasi': ['reksadana', 'saham', 'crypto', 'emas', 'dividen'],
      };

      for (final entry in keywordMap.entries) {
        if (normalizedHint.contains(entry.key) ||
            entry.value.any((k) => normalizedHint.contains(k))) {
          final matched = filteredCats.firstWhere(
            (c) => c.name.toLowerCase().contains(entry.key),
            orElse: () => filteredCats.first,
          );
          return matched.id;
        }
      }
    }

    final fallbackCat = filteredCats.firstWhere(
      (c) => c.name.toLowerCase().contains('lainnya'),
      orElse: () => filteredCats.first,
    );
    return fallbackCat.id;
  }

  DateTime _resolveDate(String? relativeDate, DateTime referenceDate) {
    if (relativeDate == null || relativeDate.isEmpty) {
      return referenceDate;
    }

    final normalized = relativeDate.toLowerCase().trim();
    if (normalized == 'today' || normalized == 'hari ini') {
      return referenceDate;
    } else if (normalized == 'yesterday' || normalized == 'kemarin') {
      return referenceDate.subtract(const Duration(days: 1));
    } else if (normalized == 'tomorrow' || normalized == 'besok') {
      return referenceDate.add(const Duration(days: 1));
    } else if (normalized == '2 days ago' ||
        normalized == 'kemarin lusa' ||
        normalized == 'dua hari lalu') {
      return referenceDate.subtract(const Duration(days: 2));
    } else if (normalized == 'in 2 days' || normalized == 'lusa' || normalized == 'dua hari lagi') {
      return referenceDate.add(const Duration(days: 2));
    }

    return referenceDate;
  }

  String _extractJsonBlock(String rawText) {
    var text = rawText.trim();
    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }

    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }

    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start != -1 && end != -1 && end >= start) {
      return text.substring(start, end + 1);
    }

    return text.trim();
  }
}
