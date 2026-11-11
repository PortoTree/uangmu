import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';

class FakeSettingsRepo implements SettingsRepository {
  String? apiKey;
  bool byok = true;

  @override
  Future<void> clearGeminiApiKey() async => apiKey = null;

  @override
  Future<String?> getGeminiApiKey() async => apiKey;

  @override
  Future<bool> isByokEnabled() async => byok;

  @override
  Future<void> saveGeminiApiKey(String key) async => apiKey = key;

  @override
  Future<void> setByokEnabled(bool enabled) async => byok = enabled;
}

void main() {
  group('GeminiVoiceService', () {
    late FakeSettingsRepo settingsRepo;
    late VoiceParsingService parsingService;
    late VoiceParsingContext parsingContext;
    final now = DateTime(2026, 11, 11);

    final wallets = [
      WalletModel(
        id: 'w-1',
        name: 'Seabank',
        type: 'bank',
        balance: 90000,
        isDefault: true,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final categories = [
      CategoryModel(
        id: 'cat_makanan',
        name: 'Makanan & Minuman',
        type: 'expense',
        icon: 'fastfood_rounded',
        createdAt: now,
      ),
    ];

    setUp(() {
      settingsRepo = FakeSettingsRepo()..apiKey = 'FAKE_KEY';
      parsingService = VoiceParsingService();
      parsingContext = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
      );
    });

    test('should send text prompt to Gemini API in BYOK mode and return parsed result', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['key'], 'FAKE_KEY');

        if (request.method == 'GET') {
          final listBody = {
            'models': [
              {
                'name': 'models/gemini-2.0-flash',
                'supportedGenerationMethods': ['generateContent'],
              }
            ]
          };
          return http.Response(jsonEncode(listBody), 200, headers: {'content-type': 'application/json'});
        }

        expect(request.method, 'POST');

        final responseBody = {
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'intent': 'record_transaction',
                      'transactions': [
                        {
                          'type': 'expense',
                          'amount': 25000,
                          'notes': 'Sate ayam',
                          'category_hint': 'makanan',
                          'wallet_hint': 'seabank',
                          'relative_date': 'today'
                        }
                      ]
                    })
                  }
                ]
              }
            }
          ]
        };

        return http.Response(jsonEncode(responseBody), 200, headers: {'content-type': 'application/json'});
      });

      final service = GeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: parsingService,
        httpClient: mockClient,
      );

      final result = await service.processTextPrompt(
        'beli sate ayam dua puluh lima ribu pakai seabank',
        context: parsingContext,
      );

      expect(result.intent, VoiceIntent.recordTransaction);
      expect(result.transactions.length, 1);
      expect(result.transactions.first.amount, 25000.0);
      expect(result.transactions.first.notes, 'Sate ayam');
      expect(result.transactions.first.resolvedWalletId, 'w-1');
    });

    test('testApiKey should return model name on success', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        final listBody = {
          'models': [
            {
              'name': 'models/gemini-2.0-flash',
              'supportedGenerationMethods': ['generateContent'],
            }
          ]
        };
        return http.Response(jsonEncode(listBody), 200, headers: {'content-type': 'application/json'});
      });

      final service = GeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: parsingService,
        httpClient: mockClient,
      );

      final model = await service.testApiKey('VALID_KEY');
      expect(model, 'gemini-2.0-flash');
    });

    test('should throw meaningful error if BYOK is enabled but API key is missing', () async {
      settingsRepo.apiKey = null;

      final service = GeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: parsingService,
      );

      expect(
        () => service.processTextPrompt('test', context: parsingContext),
        throwsA(isA<GeminiApiKeyMissingException>()),
      );
    });

    test('should throw informative error if BYOK is disabled', () async {
      settingsRepo.byok = false;

      final service = GeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: parsingService,
      );

      expect(
        () => service.processTextPrompt('test', context: parsingContext),
        throwsA(isA<GeminiApiException>().having(
          (e) => e.message,
          'message',
          contains('Mode BYOK dinonaktifkan'),
        )),
      );
    });
  });
}
