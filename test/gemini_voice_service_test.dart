import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/financial_snapshot_builder.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';

class FakeSettingsRepo implements SettingsRepository {
  String? apiKey;
  bool byok = true;
  bool autoConfirm = false;
  AiPersona persona = AiPersona.supportiveFriend;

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

  @override
  Future<AiPersona> getAiPersona() async => persona;

  @override
  Future<bool> isAutoConfirmEnabled() async => autoConfirm;

  @override
  Future<void> setAiPersona(AiPersona nextPersona) async => persona = nextPersona;

  @override
  Future<void> setAutoConfirmEnabled(bool enabled) async => autoConfirm = enabled;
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

    test('injects persona, financial snapshot, and recent chat history into Gemini prompt', () async {
      String? capturedPromptText;
      final mockClient = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-2.0-flash',
                  'supportedGenerationMethods': ['generateContent'],
                }
              ]
            }),
            200,
          );
        }

        final decodedReq = jsonDecode(request.body) as Map<String, dynamic>;
        capturedPromptText =
            (decodedReq['contents'] as List).first['parts'].first['text'] as String?;

        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'intent': 'financial_advice',
                        'conversational_response': 'Rem dulu belanja kopi ya!',
                        'suggested_followups': ['Lihat top kategori'],
                      })
                    }
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final snapshot = const FinancialSnapshotBuilder().build(
        wallets: wallets,
        transactions: [
          TransactionModel(
            id: 'tx-99',
            walletId: 'w-1',
            categoryId: 'cat_makanan',
            type: 'expense',
            amount: 45000,
            notes: 'Kopi Spesial',
            transactionDate: now,
            createdAt: now,
            wallet: wallets.first,
            category: categories.first,
          ),
        ],
        referenceDate: now,
      );

      final richContext = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
        referenceDate: now,
        persona: AiPersona.strictCoach,
        financialSnapshot: snapshot,
        recentChatHistory: const [
          VoiceChatTurn(role: 'user', text: 'Saldoku cukup gak?'),
          VoiceChatTurn(role: 'ai', text: 'Saldo Seabank kamu Rp 90.000.'),
        ],
        recentTransactions: snapshot.recentTransactions,
      );

      final service = GeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: parsingService,
        httpClient: mockClient,
      );

      final res = await service.processTextPrompt('Beli kopi lagi aman?', context: richContext);
      expect(res.intent, VoiceIntent.financialAdvice);
      expect(res.suggestedFollowups, ['Lihat top kategori']);
      expect(capturedPromptText, contains(AiPersona.strictCoach.promptInstruction));
      expect(capturedPromptText, contains('Kopi Spesial'));
      expect(capturedPromptText, contains('Saldoku cukup gak?'));
    });

    test('injects all 3 AiPersona instructions and safely parses numeric strings in visual cards', () async {
      for (final persona in AiPersona.values) {
        String capturedPrompt = '';
        final mockClient = MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'models': [
                  {
                    'name': 'models/gemini-2.0-flash',
                    'supportedGenerationMethods': ['generateContent'],
                  }
                ]
              }),
              200,
            );
          }

          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedPrompt = body['contents'][0]['parts'][0]['text'] as String;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'intent': 'financial_query',
                          'conversational_response': 'Ringkasan saldo.',
                          'visual_card': {
                            'type': 'balance_summary',
                            'title': 'Saldo',
                            'total_balance': '150000',
                            'items': [
                              {'label': 'Seabank', 'amount': '150000'}
                            ],
                          },
                        })
                      }
                    ]
                  }
                }
              ]
            }),
            200,
          );
        });

        final service = GeminiVoiceService(
          settingsRepository: settingsRepo,
          parsingService: parsingService,
          httpClient: mockClient,
        );

        final res = await service.processTextPrompt(
          'Cek saldo',
          context: VoiceParsingContext(
            wallets: wallets,
            categories: categories,
            referenceDate: now,
            persona: persona,
          ),
        );

        expect(capturedPrompt, contains(persona.promptInstruction));
        expect(res.visualCard?.totalBalance, 150000);
        expect(res.visualCard?.items.first.amount, 150000);
      }
    });
  });
}
