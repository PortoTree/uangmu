import 'dart:convert';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import '../models/parsed_voice_result.dart';
import '../models/voice_parsing_context.dart';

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

      final intentStr = decoded['intent'] as String? ?? '';
      if (intentStr == 'financial_query') {
        final queryParams = decoded['query_parameters'] is Map<String, dynamic>
            ? FinancialQueryParam.fromJson(decoded['query_parameters'] as Map<String, dynamic>)
            : null;
        return ParsedVoiceResult(
          rawTranscript: effectiveTranscript,
          intent: VoiceIntent.financialQuery,
          conversationalResponse: decoded['conversational_response'] as String?,
          queryParameters: queryParams,
        );
      } else if (intentStr == 'record_transaction') {
        final rawTxList = decoded['transactions'];
        final List<ParsedTransactionItem> items = [];

        if (rawTxList is List) {
          for (final item in rawTxList) {
            if (item is Map<String, dynamic>) {
              items.add(_parseTransactionItem(item, context.wallets, context.categories, now));
            }
          }
        } else if (decoded['transaction'] is Map<String, dynamic>) {
          items.add(_parseTransactionItem(decoded['transaction'] as Map<String, dynamic>, context.wallets, context.categories, now));
        }

        return ParsedVoiceResult(
          rawTranscript: effectiveTranscript,
          intent: VoiceIntent.recordTransaction,
          transactions: items,
        );
      } else {
        return ParsedVoiceResult(
          rawTranscript: effectiveTranscript,
          intent: VoiceIntent.unknown,
        );
      }
    } catch (_) {
      return ParsedVoiceResult(
        rawTranscript: rawTranscript,
        intent: VoiceIntent.unknown,
      );
    }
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

  String? _resolveWalletId(String? hint, List<WalletModel> wallets) {
    if (wallets.isEmpty) return null;

    if (hint != null && hint.trim().isNotEmpty) {
      final normalizedHint = hint.trim().toLowerCase();
      // 1. Exact or contains match
      for (final w in wallets) {
        final wName = w.name.toLowerCase();
        if (wName == normalizedHint || wName.contains(normalizedHint) || normalizedHint.contains(wName)) {
          return w.id;
        }
      }
    }

    // Fallback: Default wallet or first wallet
    final defaultWallet = wallets.firstWhere(
      (w) => w.isDefault,
      orElse: () => wallets.first,
    );
    return defaultWallet.id;
  }

  String? _resolveCategoryId(String? hint, String type, List<CategoryModel> categories) {
    final filteredCats = categories.where((c) => c.type == type).toList();
    if (filteredCats.isEmpty) return null;

    if (hint != null && hint.trim().isNotEmpty) {
      final normalizedHint = hint.trim().toLowerCase();

      // 1. Direct name match
      for (final c in filteredCats) {
        final cName = c.name.toLowerCase();
        if (cName == normalizedHint || cName.contains(normalizedHint) || normalizedHint.contains(cName)) {
          return c.id;
        }
      }

      // 2. Keyword heuristic dictionary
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
        if (normalizedHint.contains(entry.key) || entry.value.any((k) => normalizedHint.contains(k))) {
          final matched = filteredCats.firstWhere(
            (c) => c.name.toLowerCase().contains(entry.key),
            orElse: () => filteredCats.first,
          );
          return matched.id;
        }
      }
    }

    // Fallback: 'Lainnya' category or first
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
    } else if (normalized == '2 days ago' || normalized == 'kemarin lusa' || normalized == 'dua hari lalu') {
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

    // Locate first '{' and last '}'
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start != -1 && end != -1 && end >= start) {
      return text.substring(start, end + 1);
    }

    return text.trim();
  }
}

