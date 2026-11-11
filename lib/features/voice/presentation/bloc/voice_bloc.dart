import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/services/audio_recording_service.dart';
import '../../data/services/gemini_voice_service.dart';
import 'voice_event.dart';
import 'voice_state.dart';

class VoiceBloc extends Bloc<VoiceEvent, VoiceState> {
  final AudioRecordingService recordingService;
  final GeminiVoiceService geminiVoiceService;
  String? _currentAudioPath;

  VoiceBloc({
    required this.recordingService,
    required this.geminiVoiceService,
  }) : super(const VoiceInitial()) {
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
        emit(const VoiceError(message: 'Izin akses mikrofon diperlukan untuk mencatat suara.'));
        return;
      }

      _currentAudioPath = event.tempPath;
      await recordingService.startRecording(event.tempPath);
      emit(VoiceRecording(
        startTime: DateTime.now(),
        audioPath: event.tempPath,
      ));
    } catch (e) {
      emit(VoiceError(message: 'Gagal memulai rekaman: $e'));
    }
  }

  Future<void> _onStopRecording(
    StopRecordingVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    try {
      emit(const VoiceProcessing(message: 'Menganalisis suara dengan Gemini AI...'));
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
        wallets: event.wallets,
        categories: event.categories,
      );

      emit(VoiceSuccess(result: result));
    } on GeminiApiKeyMissingException catch (e) {
      emit(VoiceError(message: e.message, isKeyMissing: true));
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
      emit(VoiceInitial());
    }
  }

  Future<void> _onProcessText(
    ProcessTextVoiceEvent event,
    Emitter<VoiceState> emit,
  ) async {
    emit(const VoiceProcessing(message: 'Menganalisis teks dengan Gemini AI...'));
    try {
      final result = await geminiVoiceService.processTextPrompt(
        event.text,
        wallets: event.wallets,
        categories: event.categories,
      );
      emit(VoiceSuccess(result: result));
    } on GeminiApiKeyMissingException catch (e) {
      emit(VoiceError(message: e.message, isKeyMissing: true));
    } catch (e) {
      emit(VoiceError(message: 'Gagal memproses teks: $e'));
    }
  }
}

