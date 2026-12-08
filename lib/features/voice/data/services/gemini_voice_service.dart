import 'dart:convert';
import 'dart:io';
import 'package:uuid/uuid.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/financial_query_executor.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'gemini_proxy_client.dart';

class GeminiApiException implements Exception {
  final String message;
  final int? statusCode;
  const GeminiApiException(this.message, [this.statusCode]);

  @override
  String toString() => 'GeminiApiException: $message (code: $statusCode)';
}

class GeminiVoiceService {
  final VoiceParsingService parsingService;
  final GeminiProxyClient proxyClient;
  static const Uuid _uuid = Uuid();

  GeminiVoiceService({required this.parsingService, required this.proxyClient});

  String _buildSystemPrompt(VoiceParsingContext context) {
    final walletList = context.wallets
        .map((w) => '${w.name}${w.isDefault ? " (Default)" : ""}')
        .join(', ');
    final catList = context.categories
        .map((c) => '${c.name} (${c.type})')
        .join(', ');
    final ruleBlock = context.categoryRules.isEmpty
        ? ''
        : context.categoryRules
              .map(
                (r) =>
                    '- ${r.label}: Rp${r.nominal.toInt()} (${r.type}, ${r.period})',
              )
              .join('\n');
    final snapshotBlock = context.financialSnapshot?.toPromptText() ?? '';
    final marketBlock = context.marketAssets.isEmpty
        ? ''
        : context.marketAssets
              .map(
                (a) =>
                    '${a.name} (${a.category.name}) harga ${a.currentPrice} sebelumnya ${a.previousClose} perubahan ${a.changePercent.toStringAsFixed(2)}% diperbarui ${a.lastUpdated.toIso8601String()}',
              )
              .join('\n');
    final instructionBlock = context.assistantInstruction.trim().isEmpty
        ? ''
        : '\nPetunjuk Permanen Pengguna untuk Temansly:\n${context.assistantInstruction.trim()}\nIkuti petunjuk ini pada semua obrolan berikutnya kecuali bertentangan dengan aturan keamanan atau permintaan khusus yang jelas.\n';
    final memoryBlock = context.assistantMemory.isEmpty
        ? ''
        : '\nMemory Permanen Asisten (jangan dianggap sebagai hasil obrolan saat ini):\n${context.assistantMemory.map((fact) => '- $fact').join('\n')}\n';
    final historyBlock = context.recentChatHistory.isEmpty
        ? ''
        : context.recentChatHistory
              .map((t) => '${t.role == "user" ? "User" : "AI"}: ${t.text}')
              .join('\n');

    return '''
Kamu adalah Teman & Asisten Pribadi Temansly yang cerdas, hangat, dan akurat pada data nyata.
Jawab topik umum secara natural seperti asisten pribadi yang pintar. Jangan memaksa konteks keuangan, mengulik saldo, atau memberi nasihat finansial kecuali pengguna membahas keuangan atau meminta bantuan terkait keuangan.
${context.persona.promptInstruction}
${instructionBlock}${memoryBlock}
Konteks Akun/Dompet Pengguna: [$walletList]
Konteks Kategori Tersedia: [$catList]
${ruleBlock.isNotEmpty ? '\nAturan Anak Kategori Milik Pengguna:\n$ruleBlock\nGunakan anak kategori dan nominal tersebut untuk membentuk notes/category_hint. Untuk pemasukan, jika pengguna menyebut anak kategori tanpa angka spesifik, gunakan nominal aturannya. Jika pengguna menyebut angka spesifik, gunakan angka spesifik tersebut.\n' : ''}
${snapshotBlock.isNotEmpty ? '\n$snapshotBlock\n' : ''}
${marketBlock.isNotEmpty ? '\nData Pasar Saham & Forex Terbaru:\n$marketBlock\n' : ''}
${historyBlock.isNotEmpty ? '\nRiwayat Percakapan Terakhir (Gunakan untuk memahami referensi lanjutan):\n$historyBlock\n' : ''}
Aturan Wajib:
Gunakan emoji yang relevan dan wajar pada conversational_response, tetapi jangan memasukkan emoji ke dalam nilai numerik, JSON, atau card transaksi.
1. Slang nominal Indonesia: 'ceban'=10000, 'gocap'=50000, 'seceng'=1000, 'goceng'=5000, 'setengah juta'=500000, 'rb'/'ribu'=*1000, 'jt'/'juta'=*1000000.
2. Tanggal relatif: 'kemarin'->'yesterday', 'tadi'/'hari ini'->'today', 'besok'->'tomorrow', 'lusa'->'in 2 days', 'kemarin lusa'->'2 days ago'.
3. Jangan pernah mengarang saldo/angka! Jika angka sudah ada di Snapshot, gunakan angka persis dari Snapshot (kecuali kamu butuh data historis lebih lama / filter keyword spesifik -> set "needs_local_query": true).
4. Pilih SATU "intent" yang paling tepat:
   - "record_transaction": user mencatat pengeluaran/pemasukan baru (bisa multi-item).
   - "transfer_wallet": user ingin memindah/topup/swap saldo antar dompet (mis. "pindahin 200rb dari BCA ke GoPay", "topup shopeepay 100rb pakai seabank").
   - "edit_transaction": user meminta ubah/revisi/koreksi nominal, catatan, kategori, atau dompet transaksi sebelumnya.
   - "delete_transaction": user meminta hapus/batalkan transaksi sebelumnya (mis. "hapus transaksi kopi barusan").
   - "financial_query": user bertanya data keuangan (saldo, total pengeluaran, cashflow, kategori boros, progres tabungan, riwayat tertentu).
   - "financial_advice": user meminta saran, evaluasi kebiasaan belanja, atau simulasi kemampuan beli (mis. "kalau beli sepatu 600rb akhir bulan aman gak?").
   - "create_reminder": user meminta dibuatkan pengingat jadwal/tagihan, batas pengeluaran (budget limit), atau peringatan saldo minimum dompet (mis. "ingetin kalau jajan bulan ini lewat 500rb", "ingetin bayar kos 1.2jt tiap bulan", "kabari kalau saldo BCA di bawah 200rb").
   - "edit_reminder" / "delete_reminder": user ingin mengubah atau menghapus pengingat yang sudah ada.
   - "market_query": user bertanya kondisi saham/forex/data pasar terbaru. Gunakan hanya Data Pasar yang ada di konteks; jangan mengarang harga.
   - "create_wallet": user ingin menambah dompet baru (mis. "buat dompet GoPay saldo 100rb", "tambah rekening BCA").
   - "edit_wallet": user ingin mengubah nama/saldo/tipe dompet yang sudah ada atau menjadikannya dompet utama (mis. "ubah saldo BCA jadi 2jt", "ganti tipe GoPay jadi e-wallet", "jadikan BCA dompet utama").
   - "delete_wallet": user ingin menghapus dompet (mis. "hapus dompet ShopeePay").
   - "manage_category": user ingin menambah/mengubah/menghapus kategori induk atau aturan/anak kategori (mis. "tambah kategori Transportasi anak Ojek 200rb per hari", "ubah batas Kopi jadi 300rb bulanan", "hapus aturan Gaji Bulanan").
5. Selalu kembalikan JSON murni valid TANPA teks markdown di luar JSON.

Untuk "manage_category", kembalikan:
{
  "raw_transcript": "<ucapan asli>",
  "intent": "manage_category",
  "category_action": {
    "action": "create" | "edit" | "delete",
    "target": "category" | "rule",
    "type": "expense" | "income",
    "category_hint": "<nama induk>",
    "rule_hint": "<nama anak/label>",
    "name": "<nama baru kategori induk>",
    "label": "<label anak>",
    "nominal": <number>,
    "period": "daily" | "weekly" | "monthly"
  },
  "conversational_response": "<konfirmasi singkat>"
}

Format Output JSON per Intent:

1) "record_transaction":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "record_transaction",
  "transactions": [
    {
      "type": "expense" | "income",
      "amount": <number>,
      "notes": "<deskripsi>",
      "category_hint": "<nama kategori>",
      "wallet_hint": "<nama dompet atau null>",
      "relative_date": "today" | "yesterday" | "2 days ago" | "tomorrow" | "in 2 days"
    }
  ],
  "conversational_response": "<komentar singkat sesuai persona (opsional)>"
}

2) "transfer_wallet":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "transfer_wallet",
  "transfer": {
    "source_wallet_hint": "<dompet asal>",
    "target_wallet_hint": "<dompet tujuan>",
    "amount": <number>,
    "notes": "<catatan ringkas>",
    "relative_date": "today" | "yesterday"
  },
  "conversational_response": "<konfirmasi singkat ramah sesuai persona>"
}

3) "edit_transaction" atau "delete_transaction":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "edit_transaction" | "delete_transaction",
  "mutation": {
    "target_transaction_id": "<id transaksi dari daftar 15 transaksi terakhir di snapshot, atau null>",
    "target_summary": "<kata kunci / deskripsi transaksi target>",
    "new_amount": <number atau null>,
    "new_notes": "<catatan baru atau null>",
    "new_category_hint": "<kategori baru atau null>",
    "new_wallet_hint": "<dompet baru atau null>",
    "new_relative_date": "<today/yesterday/tomorrow/in 2 days/2 days ago atau null>"
  },
  "conversational_response": "<pesan konfirmasi singkat>"
}

4) "financial_query":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "financial_query",
  "query_parameters": {
    "metric": "total_expense" | "total_income" | "balance" | "cashflow" | "top_categories" | "savings_progress" | "transaction_list",
    "category": "<nama kategori atau null>",
    "period": "current_month" | "last_month" | "current_week" | "today" | "all_time",
    "wallet": "<nama dompet atau null>",
    "start_date": "<YYYY-MM-DD atau null>",
    "end_date": "<YYYY-MM-DD atau null>",
    "keyword": "<kata kunci catatan/merchant atau null>",
    "needs_local_query": true | false
  },
  "conversational_response": "<jawaban angka nyata sesuai persona>",
  "visual_card": {
    "type": "balance_summary" | "cashflow_summary" | "category_breakdown" | "savings_progress" | "transaction_list",
    "title": "<judul kartu>",
    "subtitle": "<subjudul opsional>",
    "total_balance": <number atau null>,
    "total_income": <number atau null>,
    "total_expense": <number atau null>,
    "net_cashflow": <number atau null>,
    "previous_expense": <number atau null>,
    "items": [{"label": "...", "amount": 0, "percentage": 0}]
  },
  "suggested_followups": ["<pertanyaan lanjutan 1>", "<pertanyaan lanjutan 2>"]
}

5) "financial_advice":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "financial_advice",
  "conversational_response": "<analisis berbasis angka snapshot + saran konkret sesuai persona>",
  "visual_card": <opsional kartu pendukung cashflow_summary/savings_progress/balance_summary atau null>,
  "suggested_followups": ["<pertanyaan lanjutan 1>", "<pertanyaan lanjutan 2>"]
}

6) "create_reminder":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "create_reminder",
  "reminder": {
    "reminder_type": "scheduled_bill" | "spending_limit" | "low_balance",
    "title": "<nama pengingat ringkas>",
    "amount": <number>,
    "frequency": "daily" | "weekly" | "monthly",
    "category_hint": "<nama kategori pengeluaran atau null>",
    "wallet_hint": "<nama dompet atau null>",
    "relative_date": "today" | "tomorrow" | "in 2 days",
    "time": "09:00"
  },
  "conversational_response": "<konfirmasi singkat sesuai persona>"
}

7) "create_wallet" | "edit_wallet" | "delete_wallet":
{
  "raw_transcript": "<ucapan asli>",
  "intent": "create_wallet" | "edit_wallet" | "delete_wallet",
  "wallet_action": {
    "wallet_hint": "<nama dompet target untuk edit/hapus, atau null untuk create>",
    "name": "<nama dompet baru/hasil edit>",
    "type": "cash" | "bank" | "ewallet" | "savings",
    "balance": <number atau null>,
    "is_default": true | false | null
  },
  "conversational_response": "<konfirmasi singkat sesuai persona>"
}
''';
  }

  String _extractResponseText(String responseBody) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(responseBody);
    } catch (_) {
      throw const GeminiApiException('Respon asisten tidak valid.');
    }
    final candidates = decoded is Map<String, dynamic>
        ? decoded['candidates'] as List?
        : null;
    if (candidates == null || candidates.isEmpty) {
      throw const GeminiApiException('Tidak ada respon dari Gemini AI.');
    }
    final content = candidates.first is Map<String, dynamic>
        ? (candidates.first as Map<String, dynamic>)['content']
        : null;
    final parts = content is Map<String, dynamic>
        ? content['parts'] as List?
        : null;
    final firstPart = parts != null && parts.isNotEmpty ? parts.first : null;
    if (firstPart is! Map<String, dynamic> || firstPart['text'] is! String) {
      throw const GeminiApiException('Isi respon asisten kosong.');
    }
    return firstPart['text'] as String;
  }

  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) async {
    final requestId = _uuid.v4();
    final systemPrompt = _buildSystemPrompt(context);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {'text': '$systemPrompt\n\nInput Pengguna: "$transcript"'},
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.35,
        'maxOutputTokens': 700,
      },
    };

    final response = await proxyClient.send(
      requestId: requestId,
      callKind: GeminiProxyCallKind.primary,
      request: requestBody,
    );
    final result = parsingService.parseNluResponse(
      _extractResponseText(response.body),
      context: context,
      rawTranscript: transcript,
    );
    return result.copyWith(quotaRequestId: requestId);
  }

  Future<ParsedVoiceResult> processAudioFile(
    File audioFile, {
    required VoiceParsingContext context,
  }) async {
    final requestId = _uuid.v4();
    final bytes = await audioFile.readAsBytes();
    final base64Audio = base64Encode(bytes);

    final systemPrompt = _buildSystemPrompt(context);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'inline_data': {'mime_type': 'audio/mp4', 'data': base64Audio},
            },
            {
              'text':
                  '$systemPrompt\n\nTranskripsikan audio di atas dengan akurat dan ekstrak datanya ke JSON sesuai instruksi. Pastikan field "raw_transcript" berisi transkripsi teks ucapan asli pengguna dalam Bahasa Indonesia.',
            },
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.35,
        'maxOutputTokens': 700,
      },
    };

    final response = await proxyClient.send(
      requestId: requestId,
      callKind: GeminiProxyCallKind.primary,
      request: requestBody,
    );
    final result = parsingService.parseNluResponse(
      _extractResponseText(response.body),
      context: context,
      rawTranscript: 'Rekaman Suara',
    );
    return result.copyWith(quotaRequestId: requestId);
  }

  /// Pass 2 synthesis: asks Gemini to turn exact SQLite query results into
  /// a natural persona-appropriate answer + follow-up suggestions without inventing numbers.
  Future<ParsedVoiceResult> synthesizeQueryAnswer({
    required String userQuestion,
    required ParsedVoiceResult initialResult,
    required FinancialQueryResult queryResult,
    required VoiceParsingContext context,
    required String promptRequestId,
  }) async {
    final prompt =
        '''
Kamu adalah Asisten Keuangan Temansly.
${context.persona.promptInstruction}

Pertanyaan User: "$userQuestion"
${queryResult.toFactsPromptText()}

Instruksi:
- Jawab pertanyaan user berdasarkan angka NYATA di atas saja. JANGAN ubah atau karang angka lain.
- Kembalikan JSON valid murni saja:
{
  "conversational_response": "<jawaban natural, ringkas, dan jelas sesuai persona>",
  "suggested_followups": ["<saran tanya 1>", "<saran tanya 2>"]
}
''';

    final requestBody = {
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.35,
        'maxOutputTokens': 700,
      },
    };

    final response = await proxyClient.send(
      requestId: promptRequestId,
      callKind: GeminiProxyCallKind.synthesis,
      request: requestBody,
    );
    final jsonText = _extractResponseText(response.body);

    try {
      var clean = jsonText.trim();
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start != -1 && end >= start) {
        clean = clean.substring(start, end + 1);
      }
      final map = jsonDecode(clean);
      if (map is Map<String, dynamic>) {
        final answer = (map['conversational_response'] as String?)?.trim();
        final followups =
            (map['suggested_followups'] as List?)
                ?.whereType<String>()
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .take(3)
                .toList() ??
            initialResult.suggestedFollowups;

        return initialResult.copyWith(
          conversationalResponse: (answer != null && answer.isNotEmpty)
              ? answer
              : queryResult.summaryText,
          visualCard: queryResult.visualCard,
          suggestedFollowups: followups,
        );
      }
    } catch (_) {}

    return initialResult.copyWith(
      conversationalResponse: queryResult.summaryText,
      visualCard: queryResult.visualCard,
    );
  }
}
