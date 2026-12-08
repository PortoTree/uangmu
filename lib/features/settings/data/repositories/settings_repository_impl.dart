import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final FlutterSecureStorage _storage;
  static const _legacyApiKeyKey = 'gemini_api_key';
  static const _legacyByokEnabledKey = 'byok_enabled';
  static const _aiPersonaKey = 'ai_persona';
  static const _autoConfirmKey = 'assistant_auto_confirm';
  static const _legacyAutoConfirmKey = 'ai_auto_confirm_enabled';
  static const _assistantInstructionKey = 'assistant_custom_instruction';

  SettingsRepositoryImpl({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  Future<void> clearLegacyGeminiSettings() async {
    await _storage.delete(key: _legacyApiKeyKey);
    await _storage.delete(key: _legacyByokEnabledKey);
  }

  @override
  Future<AiPersona> getAiPersona() async {
    final val = await _storage.read(key: _aiPersonaKey);
    return AiPersona.fromStorageKey(val);
  }

  @override
  Future<void> setAiPersona(AiPersona persona) async {
    await _storage.write(key: _aiPersonaKey, value: persona.storageKey);
  }

  @override
  Future<bool> isAutoConfirmEnabled() async {
    final val =
        await _storage.read(key: _autoConfirmKey) ??
        await _storage.read(key: _legacyAutoConfirmKey);
    return val == 'true';
  }

  @override
  Future<String> getAssistantInstruction() async {
    return (await _storage.read(key: _assistantInstructionKey))?.trim() ?? '';
  }

  @override
  Future<void> setAssistantInstruction(String instruction) async {
    await _storage.write(
      key: _assistantInstructionKey,
      value: instruction.trim(),
    );
  }

  @override
  Future<void> setAutoConfirmEnabled(bool enabled) async {
    await _storage.write(
      key: _autoConfirmKey,
      value: enabled ? 'true' : 'false',
    );
  }
}
