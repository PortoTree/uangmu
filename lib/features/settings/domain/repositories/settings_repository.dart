import 'package:uangmu/features/voice/domain/models/ai_persona.dart';

abstract class SettingsRepository {
  Future<String?> getGeminiApiKey();
  Future<void> saveGeminiApiKey(String apiKey);
  Future<void> clearGeminiApiKey();
  Future<bool> isByokEnabled();
  Future<void> setByokEnabled(bool enabled);
  Future<AiPersona> getAiPersona();
  Future<void> setAiPersona(AiPersona persona);
  Future<bool> isAutoConfirmEnabled();
  Future<void> setAutoConfirmEnabled(bool enabled);
  Future<String> getAssistantInstruction();
  Future<void> setAssistantInstruction(String instruction);
}
