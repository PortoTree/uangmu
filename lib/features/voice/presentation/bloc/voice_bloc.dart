import 'package:uangmu/features/voice/data/services/gemini_proxy_client.dart';
import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import '../../data/services/audio_recording_service.dart';
import '../../data/services/gemini_voice_service.dart';
import '../../domain/models/parsed_voice_result.dart';
import '../../domain/models/voice_parsing_context.dart';
import '../../domain/services/financial_query_executor.dart';
import 'voice_event.dart';
import 'voice_state.dart';

class VoiceBloc extends Bloc<VoiceEvent, VoiceState> {
  final AudioRecordingService recordingService;
  final GeminiVoiceService geminiVoiceService;
  final TransactionRepository? transactionRepository;
  final FinancialQueryExecutor queryExecutor;
  String? _currentAudioPath;

  VoiceBloc({
    required this.recordingService,
    required this.geminiVoiceService,
    this.transactionRepository,
    FinancialQueryExecutor? queryExecutor,
  }) : queryExecutor = queryExecutor ?? const FinancialQueryExecutor(),
       super(const VoiceInitial()) {
    on<StartRecordingVoiceEvent>(_onStartRecording);
    on<StopRecordingVoiceEvent>(_onStopRecording);
    on<CancelRecordingVoiceEvent>(_onCancelRecording);
    on<ProcessTextVoiceEvent>(_onProcessText);
    on<ResetVoiceEvent>((event, emit) => emit(const VoiceInitial()));
  }

  Future<void> _onStartRecording(
    StartRecordingVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    try {
      final hasPerm = await recordingService.hasPermission();
      if (!hasPerm) {
        emit(
          const VoiceError(
            message: 'Izin akses mikrofon diperlukan untuk mencatat suara.',
          ),
        );
        return;
      }

      _currentAudioPath = event.tempPath;
      await recordingService.startRecording(event.tempPath);
      emit(
        VoiceRecording(startTime: DateTime.now(), audioPath: event.tempPath),
      );
    } catch (e) {
      emit(VoiceError(message: 'Gagal memulai rekaman: $e'));
    }
  }

  Future<void> _onStopRecording(
    StopRecordingVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    try {
      emit(
        const VoiceProcessing(
          message: 'Menganalisis suara dengan Gemini AI...',
        ),
      );
      final recordedPath = await recordingService.stopRecording();
      final path = recordedPath ?? _currentAudioPath;

      if (path == null) {
        emit(const VoiceError(message: 'Tidak ada file audio yang direkam.'));
        return;
      }

      final file = File(path);
      if (!await file.exists()) {
        emit(const VoiceError(message: 'File audio tidak ditemukan.'));
        return;
      }

      final result = await geminiVoiceService.processAudioFile(
        file,
        context: event.context,
      );
      final finalized = await _finalizeResult(
        result,
        result.rawTranscript,
        event.context,
      );

      emit(VoiceSuccess(result: finalized));
    } on GeminiProxyException catch (e) {
      final isDailyPromptLimit = e.code == 'PROMPT_QUOTA_EXHAUSTED';
      emit(
        VoiceError(
          message: isDailyPromptLimit ? dailyPromptLimitMessage : e.message,
          isDailyPromptLimit: isDailyPromptLimit,
        ),
      );
    } catch (e) {
      emit(VoiceError(message: 'Gagal memproses suara: $e'));
    }
  }

  Future<void> _onCancelRecording(
    CancelRecordingVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    try {
      await recordingService.cancelRecording();
      emit(const VoiceInitial());
    } catch (e) {
      emit(const VoiceInitial());
    }
  }

  Future<void> _onProcessText(
    ProcessTextVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    emit(
      const VoiceProcessing(message: 'Menganalisis teks dengan Gemini AI...'),
    );
    try {
      final result = await geminiVoiceService.processTextPrompt(
        event.text,
        context: event.context,
      );
      final finalized = await _finalizeResult(
        result,
        event.text,
        event.context,
      );
      emit(VoiceSuccess(result: finalized));
    } on GeminiProxyException catch (e) {
      final isDailyPromptLimit = e.code == 'PROMPT_QUOTA_EXHAUSTED';
      emit(
        VoiceError(
          message: isDailyPromptLimit ? dailyPromptLimitMessage : e.message,
          isDailyPromptLimit: isDailyPromptLimit,
        ),
      );
    } catch (e) {
      emit(VoiceError(message: 'Gagal memproses teks: $e'));
    }
  }

  Future<ParsedVoiceResult> _finalizeResult(
    ParsedVoiceResult initialResult,
    String userInput,
    VoiceParsingContext context,
  ) async {
    final txRepo = transactionRepository;
    if (txRepo == null || initialResult.intent != VoiceIntent.financialQuery) {
      return initialResult;
    }

    final params = initialResult.queryParameters ?? const FinancialQueryParam();
    if (!params.needsLocalQuery && initialResult.visualCard != null) {
      return initialResult;
    }

    final queryResult = await queryExecutor.execute(
      params: params,
      transactionRepository: txRepo,
      wallets: context.wallets,
      categories: context.categories,
      referenceDate: context.referenceDate,
    );

    if (!params.needsLocalQuery) {
      return initialResult.copyWith(visualCard: queryResult.visualCard);
    }

    try {
      final promptRequestId = initialResult.quotaRequestId;
      if (promptRequestId == null) {
        return initialResult.copyWith(
          conversationalResponse: queryResult.summaryText,
          visualCard: queryResult.visualCard,
        );
      }
      return await geminiVoiceService.synthesizeQueryAnswer(
        userQuestion: userInput,
        initialResult: initialResult,
        queryResult: queryResult,
        context: context,
        promptRequestId: promptRequestId,
      );
    } catch (_) {
      return initialResult.copyWith(
        conversationalResponse: queryResult.summaryText,
        visualCard: queryResult.visualCard,
      );
    }
  }
}
