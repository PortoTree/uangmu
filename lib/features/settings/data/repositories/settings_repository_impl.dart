import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final FlutterSecureStorage _storage;
  static const _apiKeyKey = 'gemini_api_key';
  static const _byokEnabledKey = 'byok_enabled';
  static const _aiPersonaKey = 'ai_persona';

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
    await _storage.write(key: _byokEnabledKey, value: enabled ? 'true' : 'false');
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
}

