import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final FlutterSecureStorage _storage;
  static const _apiKeyKey = 'gemini_api_key';
  static const _byokEnabledKey = 'byok_enabled';
  static const _aiPersonaKey = 'ai_persona';
  static const _autoConfirmKey = 'assistant_auto_confirm';
  static const _legacyAutoConfirmKey = 'ai_auto_confirm_enabled';
  static const _assistantInstructionKey = 'assistant_custom_instruction';

  SettingsRepositoryImpl({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> getGeminiApiKey() async {
    return _storage.read(key: _apiKeyKey);
  }

  @override
  Future<void> saveGeminiApiKey(String apiKey) async {
    await _storage.write(key: _apiKeyKey, value: apiKey.trim());
  }

  @override
  Future<void> clearGeminiApiKey() async {
    await _storage.delete(key: _apiKeyKey);
  }

  @override
  Future<bool> isByokEnabled() async {
    final val = await _storage.read(key: _byokEnabledKey);
    return val == 'true';
  }

  @override
  Future<void> setByokEnabled(bool enabled) async {
    await _storage.write(
      key: _byokEnabledKey,
      value: enabled ? 'true' : 'false',
    );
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
