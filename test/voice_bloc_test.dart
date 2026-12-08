import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/voice/domain/services/financial_query_executor.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_proxy_client.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_event.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_state.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';

class MockAudioRecordingService implements AudioRecordingService {
  bool recording = false;
  bool permission = true;
  String? stoppedPath = '/fake/audio.m4a';

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> startRecording(String path) async {
    recording = true;
  }

  @override
  Future<String?> stopRecording() async {
    recording = false;
    return stoppedPath;
  }

  @override
  Future<void> cancelRecording() async {
    recording = false;
  }

  @override
  Future<bool> isRecording() async => recording;
}

class FakeGeminiVoiceService extends GeminiVoiceService {
  ParsedVoiceResult? mockResult;
  Exception? errorToThrow;

  FakeGeminiVoiceService()
    : super(
        parsingService: VoiceParsingService(),
        proxyClient: GeminiProxyClient(
          endpoint: Uri.parse(
            'https://example.supabase.co/functions/v1/gemini-proxy',
          ),
          publishableKey: 'test-key',
          accessTokenProvider: () async => null,
        ),
      );

  @override
  Future<ParsedVoiceResult> processAudioFile(
    File audioFile, {
    required VoiceParsingContext context,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    final result =
        mockResult ??
        const ParsedVoiceResult(
          rawTranscript: 'Test Voice',
          intent: VoiceIntent.recordTransaction,
        );
    return result.copyWith(
      quotaRequestId: result.quotaRequestId ?? 'test-prompt-id',
    );
  }

  @override
  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    final result =
        mockResult ??
        const ParsedVoiceResult(
          rawTranscript: 'Test Text',
          intent: VoiceIntent.recordTransaction,
        );
    return result.copyWith(
      quotaRequestId: result.quotaRequestId ?? 'test-prompt-id',
    );
  }

  double? lastSynthesizedTotal;

  @override
  Future<ParsedVoiceResult> synthesizeQueryAnswer({
    required String userQuestion,
    required ParsedVoiceResult initialResult,
    required FinancialQueryResult queryResult,
    required VoiceParsingContext context,
    required String promptRequestId,
  }) async {
    lastSynthesizedTotal = queryResult.totalAmount;
    return initialResult.copyWith(
      conversationalResponse:
          'Total dari SQLite: Rp ${queryResult.totalAmount.toInt()}',
      visualCard: queryResult.visualCard,
      suggestedFollowups: const ['Lihat bulan ini'],
    );
  }
}

void main() {
  group('VoiceBloc', () {
    late MockAudioRecordingService recordingService;
    late FakeGeminiVoiceService geminiService;
    late VoiceBloc voiceBloc;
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
      recordingService = MockAudioRecordingService();
      geminiService = FakeGeminiVoiceService();
      voiceBloc = VoiceBloc(
        recordingService: recordingService,
        geminiVoiceService: geminiService,
      );
      parsingContext = VoiceParsingContext(
        wallets: wallets,
        categories: categories,
      );
    });

    tearDown(() {
      voiceBloc.close();
    });

    test('initial state is VoiceInitial', () {
      expect(voiceBloc.state, isA<VoiceInitial>());
    });

    test('start recording transitions to VoiceRecording state', () async {
      voiceBloc.add(StartRecordingVoiceEvent(tempPath: '/fake/audio.m4a'));

      await expectLater(voiceBloc.stream, emits(isA<VoiceRecording>()));
    });

    test('stop recording triggers processing and yields VoiceSuccess', () async {
      final tempFile = File(
        '${Directory.systemTemp.path}/test_audio_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await tempFile.writeAsString('dummy audio data');
      recordingService.stoppedPath = tempFile.path;

      geminiService.mockResult = ParsedVoiceResult(
        rawTranscript: 'beli nasi padang dua puluh ribu',
        intent: VoiceIntent.recordTransaction,
        transactions: [
          ParsedTransactionItem(
            type: TransactionType.expense,
            amount: 20000,
            notes: 'Nasi padang',
            resolvedDate: DateTime(2026, 11, 11),
          ),
        ],
      );

      voiceBloc.add(StartRecordingVoiceEvent(tempPath: tempFile.path));
      await Future.delayed(const Duration(milliseconds: 50));

      voiceBloc.add(StopRecordingVoiceEvent(context: parsingContext));

      await expectLater(
        voiceBloc.stream,
        emitsInOrder([isA<VoiceProcessing>(), isA<VoiceSuccess>()]),
      );

      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    });

    test('surfaces quota errors from Gemini proxy', () async {
      geminiService.errorToThrow = const GeminiProxyException(
        code: 'PROMPT_QUOTA_EXHAUSTED',
        message: 'Jatah harian habis.',
        statusCode: 429,
        used: 5,
        limit: 5,
      );

      voiceBloc.add(
        ProcessTextVoiceEvent(text: 'beli kopi', context: parsingContext),
      );

      await expectLater(
        voiceBloc.stream,
        emitsInOrder([
          isA<VoiceProcessing>(),
          predicate<VoiceError>(
            (state) =>
                state.message == dailyPromptLimitMessage &&
                state.isDailyPromptLimit,
          ),
        ]),
      );
    });

    test(
      'executes 2-step local SQLite query when needsLocalQuery is true and attaches visual card',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        final walletRepo = WalletRepositoryImpl(database: db);
        final categoryRepo = CategoryRepositoryImpl(database: db);
        final txRepo = TransactionRepositoryImpl(database: db);
        await categoryRepo.initDefaultCategories();
        await walletRepo.createWallet(
          name: 'BCA',
          type: 'bank',
          initialBalance: 1000000,
        );
        final dbWallets = await walletRepo.getWallets();
        await txRepo.createTransaction(
          walletId: dbWallets.first.id,
          categoryId: 'cat_makanan',
          type: 'expense',
          amount: 65000,
          notes: 'Kopi Bulan Lalu',
          transactionDate: DateTime(2026, 10, 15),
        );

        final localBloc = VoiceBloc(
          recordingService: recordingService,
          geminiVoiceService: geminiService,
          transactionRepository: txRepo,
        );

        geminiService.mockResult = const ParsedVoiceResult(
          rawTranscript: 'berapa pengeluaran kopi bulan lalu?',
          intent: VoiceIntent.financialQuery,
          queryParameters: FinancialQueryParam(
            metric: 'total_expense',
            period: 'last_month',
            keyword: 'kopi',
            needsLocalQuery: true,
          ),
        );

        localBloc.add(
          ProcessTextVoiceEvent(
            text: 'berapa pengeluaran kopi bulan lalu?',
            context: VoiceParsingContext(
              wallets: dbWallets,
              categories: await categoryRepo.getCategories('expense'),
              referenceDate: DateTime(2026, 11, 11),
            ),
          ),
        );

        await expectLater(
          localBloc.stream,
          emitsInOrder([
            isA<VoiceProcessing>(),
            predicate<VoiceSuccess>(
              (state) =>
                  state.result.conversationalResponse ==
                      'Total dari SQLite: Rp 65000' &&
                  state.result.visualCard?.type ==
                      AiVisualCardType.transactionList &&
                  state.result.suggestedFollowups.contains('Lihat bulan ini'),
            ),
          ]),
        );

        expect(geminiService.lastSynthesizedTotal, 65000);
        await localBloc.close();
        await db.close();
      },
    );
  });
}
