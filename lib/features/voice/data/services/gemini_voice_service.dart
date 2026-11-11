import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';

class GeminiApiKeyMissingException implements Exception {
  final String message;
  const GeminiApiKeyMissingException([this.message = 'Gemini API Key belum diatur di Pengaturan.']);

  @override
  String toString() => message;
}

class GeminiApiException implements Exception {
  final String message;
  final int? statusCode;
  const GeminiApiException(this.message, [this.statusCode]);

  @override
  String toString() => 'GeminiApiException: $message (code: $statusCode)';
}

class GeminiVoiceService {
  final SettingsRepository settingsRepository;
  final VoiceParsingService parsingService;
  final http.Client _httpClient;

  String? _cachedActiveModelUrl;

  static const _candidateModels = [
    'gemini-2.5-flash',
    'gemini-2.0-flash',
    'gemini-2.0-flash-exp',
    'gemini-1.5-flash-latest',
    'gemini-1.5-flash',
  ];

  GeminiVoiceService({
    required this.settingsRepository,
    required this.parsingService,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  void clearModelCache() {
    _cachedActiveModelUrl = null;
  }

  Future<String> testApiKey(String apiKey) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw const GeminiApiException('API Key kosong.');
    }

    String? lastErrorMsg;
    int? lastStatus;

    for (final apiVersion in ['v1beta', 'v1']) {
      final listUrl = Uri.parse('https://generativelanguage.googleapis.com/$apiVersion/models?key=$cleanKey');
      try {
        final res = await _httpClient.get(listUrl);
        if (res.statusCode == 200) {
          final dynamic decoded = jsonDecode(res.body);
          final models = decoded['models'] as List?;
          if (models != null && models.isNotEmpty) {
            final supported = <String>[];
            for (final m in models) {
              if (m is Map<String, dynamic>) {
                final name = m['name'] as String? ?? '';
                final methods = (m['supportedGenerationMethods'] as List?)?.cast<String>() ?? [];
                if (methods.contains('generateContent')) {
                  supported.add(name);
                }
              }
            }

            if (supported.isNotEmpty) {
              final chosen = supported.firstWhere(
                (m) => m.contains('flash') && !m.contains('8b'),
                orElse: () => supported.firstWhere(
                  (m) => m.contains('flash'),
                  orElse: () => supported.first,
                ),
              );
              _cachedActiveModelUrl = 'https://generativelanguage.googleapis.com/$apiVersion/$chosen';
              return chosen.replaceFirst('models/', '');
            }
          }
        } else {
          lastStatus = res.statusCode;
          try {
            final errJson = jsonDecode(res.body);
            lastErrorMsg = errJson['error']?['message'] ?? res.body;
          } catch (_) {
            lastErrorMsg = res.body;
          }
        }
      } catch (e) {
        lastErrorMsg = e.toString();
      }
    }

    throw GeminiApiException(lastErrorMsg ?? 'Tidak dapat terhubung ke Google AI.', lastStatus);
  }

  Future<String> _resolveModelEndpoint(String apiKey) async {
    if (_cachedActiveModelUrl != null) {
      return _cachedActiveModelUrl!;
    }

    // Try dynamic discovery first
    for (final apiVersion in ['v1beta', 'v1']) {
      final listUrl = Uri.parse('https://generativelanguage.googleapis.com/$apiVersion/models?key=$apiKey');
      try {
        final res = await _httpClient.get(listUrl);
        if (res.statusCode == 200) {
          final dynamic decoded = jsonDecode(res.body);
          final models = decoded['models'] as List?;
          if (models != null && models.isNotEmpty) {
            final supported = <String>[];
            for (final m in models) {
              if (m is Map<String, dynamic>) {
                final name = m['name'] as String? ?? '';
                final methods = (m['supportedGenerationMethods'] as List?)?.cast<String>() ?? [];
                if (methods.contains('generateContent')) {
                  supported.add(name);
                }
              }
            }

            if (supported.isNotEmpty) {
              final chosen = supported.firstWhere(
                (m) => m.contains('flash') && !m.contains('8b'),
                orElse: () => supported.firstWhere(
                  (m) => m.contains('flash'),
                  orElse: () => supported.first,
                ),
              );
              _cachedActiveModelUrl = 'https://generativelanguage.googleapis.com/$apiVersion/$chosen';
              return _cachedActiveModelUrl!;
            }
          }
        }
      } catch (_) {}
    }

    // Fallback to candidate models
    return 'https://generativelanguage.googleapis.com/v1beta/models/${_candidateModels.first}';
  }

  String _buildSystemPrompt({
    required List<WalletModel> wallets,
    required List<CategoryModel> categories,
  }) {
    final walletList = wallets.map((w) => '${w.name}${w.isDefault ? " (Default)" : ""}').join(', ');
    final catList = categories.map((c) => '${c.name} (${c.type})').join(', ');

    return '''
Kamu adalah Asisten Finansial Cerdas (UangMu). Tugasmu mengekstrak ucapan atau audio pengguna berbahasa Indonesia menjadi JSON terstruktur murni.

Konteks Akun/Dompet Pengguna: [$walletList]
Konteks Kategori Tersedia: [$catList]

Aturan Parsing Finansial Bahasa Indonesia:
1. Pahami slang/angka: 'ceban' = 10000, 'gocap' = 50000, 'seceng' = 1000, 'goceng' = 5000, 'setengah juta' = 500000, 'seratus rebu' = 100000.
2. Tanggal relatif: 'kemarin' -> 'yesterday', 'tadi' / 'hari ini' -> 'today', 'besok' -> 'tomorrow', 'lusa' -> 'in 2 days', 'kemarin lusa' -> '2 days ago'.
3. Intent classification:
   - Jika pengguna menyebutkan transaksi baru (bisa multi-item atau single-item): intent = "record_transaction".
   - Jika pengguna bertanya saldo/pengeluaran/kondisi keuangan: intent = "financial_query".
4. Output WAJIB berupa JSON murni dengan format persis:

Jika intent = "record_transaction":
{
  "raw_transcript": "<transkripsi teks ucapan asli dalam Bahasa Indonesia>",
  "intent": "record_transaction",
  "transactions": [
    {
      "type": "expense" | "income",
      "amount": <number>,
      "notes": "<deskripsi>",
      "category_hint": "<nama kategori paling cocok>",
      "wallet_hint": "<nama dompet jika disebut, atau null>",
      "relative_date": "today" | "yesterday" | "2 days ago" | "in 2 days" | "tomorrow"
    }
  ]
}

Jika intent = "financial_query":
{
  "raw_transcript": "<transkripsi teks ucapan asli dalam Bahasa Indonesia>",
  "intent": "financial_query",
  "query_parameters": {
    "metric": "total_expense" | "total_income" | "balance",
    "category": "<kategori jika spesifik, atau null>",
    "period": "current_month" | "today" | "all_time",
    "wallet": "<dompet jika spesifik, atau null>"
  },
  "conversational_response": "<jawaban ramah dan ringkas dalam Bahasa Indonesia>"
}

JANGAN sertakan teks di luar JSON. Kembalikan JSON valid saja.
''';
  }

  Future<http.Response> _postWithFallback(
    String apiKey,
    Map<String, dynamic> requestBody,
  ) async {
    final endpoint = await _resolveModelEndpoint(apiKey);
    final url = Uri.parse('$endpoint:generateContent?key=$apiKey');

    try {
      final response = await _httpClient.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        return response;
      }

      // If 404, invalidate cache and try candidate fallback list
      _cachedActiveModelUrl = null;
      for (final model in _candidateModels) {
        final fallbackUrl = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey');
        final res = await _httpClient.post(
          fallbackUrl,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(requestBody),
        );
        if (res.statusCode == 200) {
          _cachedActiveModelUrl = 'https://generativelanguage.googleapis.com/v1beta/models/$model';
          return res;
        }
      }

      // If all candidates still fail, parse error message
      String message = response.body;
      try {
        final errJson = jsonDecode(response.body);
        message = errJson['error']?['message'] ?? response.body;
      } catch (_) {}

      throw GeminiApiException(message, response.statusCode);
    } catch (e) {
      if (e is GeminiApiException) rethrow;
      throw GeminiApiException('Koneksi ke Gemini AI gagal: $e');
    }
  }

  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required List<WalletModel> wallets,
    required List<CategoryModel> categories,
    DateTime? referenceDate,
  }) async {
    final apiKey = await _getApiKey();
    final systemPrompt = _buildSystemPrompt(wallets: wallets, categories: categories);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {'text': '$systemPrompt\n\nInput Pengguna: "$transcript"'}
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
      }
    };

    final response = await _postWithFallback(apiKey, requestBody);

    final dynamic decoded = jsonDecode(response.body);
    final candidates = decoded['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw const GeminiApiException('Tidak ada respon dari Gemini AI');
    }

    final content = candidates[0]['content'];
    final parts = content?['parts'] as List?;
    final jsonText = parts != null && parts.isNotEmpty ? parts[0]['text'] as String : '';

    return parsingService.parseNluResponse(
      jsonText,
      wallets: wallets,
      categories: categories,
      referenceDate: referenceDate,
      rawTranscript: transcript,
    );
  }

  Future<ParsedVoiceResult> processAudioFile(
    File audioFile, {
    required List<WalletModel> wallets,
    required List<CategoryModel> categories,
    DateTime? referenceDate,
  }) async {
    final apiKey = await _getApiKey();
    final bytes = await audioFile.readAsBytes();
    final base64Audio = base64Encode(bytes);

    final systemPrompt = _buildSystemPrompt(wallets: wallets, categories: categories);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'inline_data': {
                'mime_type': 'audio/mp4',
                'data': base64Audio,
              }
            },
            {
              'text': '$systemPrompt\n\nTranskripsikan audio di atas dan ekstrak datanya ke JSON sesuai instruksi.'
            }
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
      }
    };

    final response = await _postWithFallback(apiKey, requestBody);

    final dynamic decoded = jsonDecode(response.body);
    final candidates = decoded['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw const GeminiApiException('Tidak ada respon dari Gemini AI');
    }

    final content = candidates[0]['content'];
    final parts = content?['parts'] as List?;
    final jsonText = parts != null && parts.isNotEmpty ? parts[0]['text'] as String : '';

    return parsingService.parseNluResponse(
      jsonText,
      wallets: wallets,
      categories: categories,
      referenceDate: referenceDate,
      rawTranscript: 'Rekaman Suara',
    );
  }

  Future<String> _getApiKey() async {
    final key = await settingsRepository.getGeminiApiKey();
    if (key == null || key.trim().isEmpty) {
      throw const GeminiApiKeyMissingException();
    }
    return key.trim();
  }
}
