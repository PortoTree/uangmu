import 'package:equatable/equatable.dart';
import '../../domain/models/voice_parsing_context.dart';

abstract class VoiceEvent extends Equatable {
  const VoiceEvent();

  @override
  List<Object?> get props => [];
}

class StartRecordingVoiceEvent extends VoiceEvent {
  final String tempPath;

  const StartRecordingVoiceEvent({required this.tempPath});

  @override
  List<Object?> get props => [tempPath];
}

class StopRecordingVoiceEvent extends VoiceEvent {
  final VoiceParsingContext context;

  const StopRecordingVoiceEvent({required this.context});

  @override
  List<Object?> get props => [context];
}

class CancelRecordingVoiceEvent extends VoiceEvent {
  const CancelRecordingVoiceEvent();
}

class ProcessTextVoiceEvent extends VoiceEvent {
  final String text;
  final VoiceParsingContext context;

  const ProcessTextVoiceEvent({
    required this.text,
    required this.context,
  });

  @override
  List<Object?> get props => [text, context];
}

class ResetVoiceEvent extends VoiceEvent {
  const ResetVoiceEvent();
}
