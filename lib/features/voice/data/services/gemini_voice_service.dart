import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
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
  List<String> _discoveredModels = [];

  static const _candidateModels = [
    'gemini-2.5-flash-lite',
    'gemini-flash-latest',
    'gemini-3.7-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash',
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-flash-lite-latest',
    'gemini-3.8-flash',
    'gemini-2.0-flash',
    'gemini-1.5-flash',
  ];

  GeminiVoiceService({
    required this.settingsRepository,
    required this.parsingService,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  void clearModelCache() {
    _cachedActiveModelUrl = null;
    _discoveredModels.clear();
  }

  Future<String> _findSupportedFlashEndpoint(String apiKey) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw const GeminiApiException('API Key kosong.');
    }

    String? lastErrorMsg;
    int? lastStatus;

    for (final apiVersion in ['v1beta', 'v1']) {
      final listUrl = Uri.parse('https://generativelanguage.googleapis.com/$apiVersion/models?key=$cleanKey');
      try {
        final res = await _httpClient.get(listUrl).timeout(const Duration(seconds: 10));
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
              _discoveredModels = supported;
              // ignore: avoid_print
              print('[GeminiVoice] Supported generateContent models: $supported');
              String? chosen;
              for (final candidate in _candidateModels) {
                final match = supported.firstWhere(
                  (m) => m.contains(candidate),
                  orElse: () => '',
                );
                if (match.isNotEmpty) {
                  chosen = match;
                  break;
                }
              }
              chosen ??= supported.firstWhere(
                (m) => m.contains('flash'),
                orElse: () => supported.first,
              );
              final modelEndpoint = 'https://generativelanguage.googleapis.com/$apiVersion/$chosen';
              _cachedActiveModelUrl = modelEndpoint;
              return modelEndpoint;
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

  Future<String> testApiKey(String apiKey) async {
    final endpoint = await _findSupportedFlashEndpoint(apiKey);
    final uri = Uri.parse(endpoint);
    final segments = uri.pathSegments;
    return segments.isNotEmpty ? segments.last.replaceFirst('models/', '') : _candidateModels.first;
  }

  Future<String> _resolveModelEndpoint(String apiKey) async {
    if (_cachedActiveModelUrl != null) {
      return _cachedActiveModelUrl!;
    }
    try {
      return await _findSupportedFlashEndpoint(apiKey);
    } catch (_) {
      // Fallback to top candidate if discovery fails or network issues
      _cachedActiveModelUrl = 'https://generativelanguage.googleapis.com/v1beta/models/${_candidateModels.first}';
      return _cachedActiveModelUrl!;
    }
  }

  String _buildSystemPrompt(VoiceParsingContext context) {
    final walletList = context.wallets.map((w) => '${w.name}${w.isDefault ? " (Default)" : ""}').join(', ');
    final catList = context.categories.map((c) => '${c.name} (${c.type})').join(', ');

    return '''
Kamu adalah Asisten Finansial Cerdas (+UangMu). Tugasmu mengekstrak ucapan atau audio pengguna berbahasa Indonesia menjadi JSON terstruktur murni.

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
    // ignore: avoid_print
    print('[GeminiVoice] Posting generateContent to: $endpoint');

    try {
      final response = await _httpClient
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestBody),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return response;
      }

      // ignore: avoid_print
      print('[GeminiVoice] Primary endpoint returned status ${response.statusCode}: ${response.body}');

      // If error (503, 404, 429, etc.), invalidate cache and try next candidate models
      if (response.statusCode >= 400) {
        _cachedActiveModelUrl = null;

        final candidatesToTry = <String>[];
        // 1. Add all preferred candidate models
        for (final m in _candidateModels) {
          if (!endpoint.contains(m) && !candidatesToTry.contains(m)) {
            candidatesToTry.add(m);
          }
        }
        // 2. Add any other discovered models that support generateContent
        for (final m in _discoveredModels) {
          final clean = m.replaceFirst('models/', '');
          if (!endpoint.contains(clean) && !candidatesToTry.contains(clean)) {
            candidatesToTry.add(clean);
          }
        }

        for (final model in candidatesToTry) {
          final fallbackUrl = Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey');
          // ignore: avoid_print
          print('[GeminiVoice] Trying fallback candidate: $model');
          try {
            final res = await _httpClient
                .post(
                  fallbackUrl,
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(requestBody),
                )
                .timeout(const Duration(seconds: 25));
            // ignore: avoid_print
            print('[GeminiVoice] Fallback candidate $model returned: ${res.statusCode}');
            if (res.statusCode == 200) {
              _cachedActiveModelUrl =
                  'https://generativelanguage.googleapis.com/v1beta/models/$model';
              return res;
            }
          } catch (e) {
            // ignore: avoid_print
            print('[GeminiVoice] Fallback candidate $model error: $e');
          }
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
    required VoiceParsingContext context,
  }) async {
    final apiKey = await _getApiKey();
    final systemPrompt = _buildSystemPrompt(context);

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
      context: context,
      rawTranscript: transcript,
    );
  }

  Future<ParsedVoiceResult> processAudioFile(
    File audioFile, {
    required VoiceParsingContext context,
  }) async {
    final apiKey = await _getApiKey();
    final bytes = await audioFile.readAsBytes();
    final base64Audio = base64Encode(bytes);

    final systemPrompt = _buildSystemPrompt(context);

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
              'text': '$systemPrompt\n\nTranskripsikan audio di atas dengan akurat dan ekstrak datanya ke JSON sesuai instruksi. Pastikan field "raw_transcript" berisi transkripsi teks ucapan asli pengguna dalam Bahasa Indonesia.'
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
      context: context,
      rawTranscript: 'Rekaman Suara',
    );
  }

  Future<String> _getApiKey() async {
    final isByok = await settingsRepository.isByokEnabled();
    if (!isByok) {
      throw const GeminiApiException(
        'Mode BYOK dinonaktifkan. Mode server default belum dikonfigurasi. Silakan aktifkan BYOK di Pengaturan.',
      );
    }

    final key = await settingsRepository.getGeminiApiKey();
    if (key == null || key.trim().isEmpty) {
      throw const GeminiApiKeyMissingException();
    }
    return key.trim();
  }
}
