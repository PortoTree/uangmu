import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/voice/data/services/gemini_proxy_client.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/financial_query_executor.dart';
import 'package:uangmu/features/voice/domain/services/financial_snapshot_builder.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';

void main() {
  group('GeminiVoiceService', () {
    final now = DateTime(2026, 11, 11);
    final wallet = WalletModel(
      id: 'w-1',
      name: 'Seabank',
      type: 'bank',
      balance: 90000,
      isDefault: true,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    final category = CategoryModel(
      id: 'cat_makanan',
      name: 'Makanan & Minuman',
      type: 'expense',
      icon: 'fastfood_rounded',
      createdAt: now,
    );

    GeminiVoiceService serviceWith(http.Client client) {
      return GeminiVoiceService(
        parsingService: VoiceParsingService(),
        proxyClient: GeminiProxyClient(
          endpoint: Uri.parse(
            'https://project.supabase.co/functions/v1/gemini-proxy',
          ),
          publishableKey: 'publishable-test',
          accessTokenProvider: () async => 'guest-session-jwt',
          httpClient: client,
        ),
      );
    }

    test(
      'routes text prompt through the proxy and attaches one quota request ID',
      () async {
        final mockClient = MockClient((request) async {
          final envelope = jsonDecode(request.body) as Map<String, dynamic>;
          expect(envelope['callKind'], 'primary');
          expect(envelope['requestId'], isA<String>());
          expect(request.url.path, '/functions/v1/gemini-proxy');
          expect(request.headers['authorization'], 'Bearer guest-session-jwt');
          return http.Response(
            jsonEncode({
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
                              'relative_date': 'today',
                            },
                          ],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final result = await serviceWith(mockClient).processTextPrompt(
          'beli sate ayam dua puluh lima ribu pakai seabank',
          context: VoiceParsingContext(
            wallets: [wallet],
            categories: [category],
          ),
        );

        expect(result.intent, VoiceIntent.recordTransaction);
        expect(result.transactions.single.amount, 25000);
        expect(result.transactions.single.resolvedWalletId, wallet.id);
        expect(result.quotaRequestId, isNotEmpty);
      },
    );

    test(
      'preserves persona, memory, and financial context in the proxied prompt',
      () async {
        String? capturedPrompt;
        final mockClient = MockClient((request) async {
          final envelope = jsonDecode(request.body) as Map<String, dynamic>;
          final proxyRequest = envelope['request'] as Map<String, dynamic>;
          final contents = proxyRequest['contents'] as List;
          final parts = contents.first['parts'] as List;
          capturedPrompt =
              (parts.first as Map<String, dynamic>)['text'] as String;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'intent': 'financial_advice',
                          'conversational_response':
                              'Rem dulu belanja kopi ya!',
                          'suggested_followups': ['Lihat top kategori'],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });
        final snapshot = const FinancialSnapshotBuilder().build(
          wallets: [wallet],
          transactions: [
            TransactionModel(
              id: 'tx-99',
              walletId: wallet.id,
              categoryId: category.id,
              type: 'expense',
              amount: 45000,
              notes: 'Kopi Spesial',
              transactionDate: now,
              createdAt: now,
              wallet: wallet,
              category: category,
            ),
          ],
          referenceDate: now,
        );
        final context = VoiceParsingContext(
          wallets: [wallet],
          categories: [category],
          referenceDate: now,
          persona: AiPersona.strictCoach,
          financialSnapshot: snapshot,
          recentChatHistory: const [
            VoiceChatTurn(role: 'user', text: 'Saldoku cukup gak?'),
          ],
          assistantInstruction: 'Namamu Pampam.',
          assistantMemory: const ['User suka jawaban ringkas.'],
        );

        final result = await serviceWith(
          mockClient,
        ).processTextPrompt('Beli kopi lagi aman?', context: context);

        expect(result.intent, VoiceIntent.financialAdvice);
        expect(
          capturedPrompt,
          contains(AiPersona.strictCoach.promptInstruction),
        );
        expect(capturedPrompt, contains('Kopi Spesial'));
        expect(capturedPrompt, contains('Namamu Pampam.'));
        expect(capturedPrompt, contains('User suka jawaban ringkas.'));
        expect(capturedPrompt, contains('Saldoku cukup gak?'));
      },
    );

    test(
      'synthesis reuses the primary request ID instead of consuming another prompt',
      () async {
        final requestId = 'f98c1d73-9181-4f3a-8fd5-d50f82dcb8ef';
        final mockClient = MockClient((request) async {
          final envelope = jsonDecode(request.body) as Map<String, dynamic>;
          expect(envelope['requestId'], requestId);
          expect(envelope['callKind'], 'synthesis');
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'conversational_response':
                              'Gaji bulan ini Rp1.500.000.',
                          'suggested_followups': <String>[],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });
        const visualCard = AiVisualCardData(
          type: AiVisualCardType.balanceSummary,
          title: 'Ringkasan',
          totalBalance: 100,
        );
        final initial = ParsedVoiceResult(
          rawTranscript: 'berapa gajiku',
          intent: VoiceIntent.financialQuery,
          quotaRequestId: requestId,
        );
        const queryResult = FinancialQueryResult(
          totalAmount: 1500000,
          totalIncome: 1500000,
          totalExpense: 0,
          transactionCount: 1,
          periodLabel: 'Bulan ini',
          summaryText: 'Pemasukan Rp1.500.000',
          matchingTransactions: [],
          visualCard: visualCard,
        );

        final result = await serviceWith(mockClient).synthesizeQueryAnswer(
          userQuestion: initial.rawTranscript,
          initialResult: initial,
          queryResult: queryResult,
          context: VoiceParsingContext(
            wallets: [wallet],
            categories: [category],
          ),
          promptRequestId: requestId,
        );

        expect(result.conversationalResponse, 'Gaji bulan ini Rp1.500.000.');
        expect(result.quotaRequestId, requestId);
      },
    );
  });
}
