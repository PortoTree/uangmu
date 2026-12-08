import 'package:equatable/equatable.dart';
import '../../domain/models/parsed_voice_result.dart';

const dailyPromptLimitMessage =
    'Maaf, kamu terkena limit harian. Login atau upgrade ke premium untuk lanjut ngobrol bersama';

abstract class VoiceState extends Equatable {
  const VoiceState();

  @override
  List<Object?> get props => [];
}

class VoiceInitial extends VoiceState {
  const VoiceInitial();
}

class VoiceRecording extends VoiceState {
  final DateTime startTime;
  final String audioPath;

  const VoiceRecording({required this.startTime, required this.audioPath});

  @override
  List<Object?> get props => [startTime, audioPath];
}

class VoiceProcessing extends VoiceState {
  final String message;

  const VoiceProcessing({
    this.message = 'Memproses rekaman dengan Gemini AI...',
  });

  @override
  List<Object?> get props => [message];
}

class VoiceSuccess extends VoiceState {
  final ParsedVoiceResult result;

  const VoiceSuccess({required this.result});

  @override
  List<Object?> get props => [result];
}

class VoiceError extends VoiceState {
  final String message;
  final bool isKeyMissing;
  final bool isDailyPromptLimit;

  const VoiceError({
    required this.message,
    this.isKeyMissing = false,
    this.isDailyPromptLimit = false,
  });

  @override
  List<Object?> get props => [message, isKeyMissing, isDailyPromptLimit];
}
