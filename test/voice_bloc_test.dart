import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_event.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_state.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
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
          settingsRepository: _DummySettingsRepo(),
          parsingService: VoiceParsingService(),
        );

  @override
  Future<ParsedVoiceResult> processAudioFile(
    File audioFile, {
    required VoiceParsingContext context,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return mockResult ??
        const ParsedVoiceResult(
          rawTranscript: 'Test Voice',
          intent: VoiceIntent.recordTransaction,
        );
  }

  @override
  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return mockResult ??
        const ParsedVoiceResult(
          rawTranscript: 'Test Text',
          intent: VoiceIntent.recordTransaction,
        );
  }
}

class _DummySettingsRepo implements SettingsRepository {
  @override
  Future<void> clearGeminiApiKey() async {}
  @override
  Future<String?> getGeminiApiKey() async => 'dummy';
  @override
  Future<bool> isByokEnabled() async => true;
  @override
  Future<void> saveGeminiApiKey(String key) async {}
  @override
  Future<void> setByokEnabled(bool enabled) async {}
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

      await expectLater(
        voiceBloc.stream,
        emits(isA<VoiceRecording>()),
      );
    });

    test('stop recording triggers processing and yields VoiceSuccess', () async {
      final tempFile = File('${Directory.systemTemp.path}/test_audio_${DateTime.now().millisecondsSinceEpoch}.m4a');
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

      voiceBloc.add(StopRecordingVoiceEvent(
        context: parsingContext,
      ));

      await expectLater(
        voiceBloc.stream,
        emitsInOrder([
          isA<VoiceProcessing>(),
          isA<VoiceSuccess>(),
        ]),
      );

      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    });

    test('yields VoiceError with isKeyMissing true when GeminiApiKeyMissingException is thrown', () async {
      geminiService.errorToThrow = const GeminiApiKeyMissingException();

      voiceBloc.add(ProcessTextVoiceEvent(
        text: 'beli kopi',
        context: parsingContext,
      ));

      await expectLater(
        voiceBloc.stream,
        emitsInOrder([
          isA<VoiceProcessing>(),
          predicate<VoiceError>((state) => state.isKeyMissing == true),
        ]),
      );
    });
  });
}
