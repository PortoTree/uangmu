import 'package:equatable/equatable.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';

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
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;

  const StopRecordingVoiceEvent({
    required this.wallets,
    required this.categories,
  });

  @override
  List<Object?> get props => [wallets, categories];
}

class CancelRecordingVoiceEvent extends VoiceEvent {
  const CancelRecordingVoiceEvent();
}

class ProcessTextVoiceEvent extends VoiceEvent {
  final String text;
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;

  const ProcessTextVoiceEvent({
    required this.text,
    required this.wallets,
    required this.categories,
  });

  @override
  List<Object?> get props => [text, wallets, categories];
}

class ResetVoiceEvent extends VoiceEvent {
  const ResetVoiceEvent();
}

