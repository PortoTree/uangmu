abstract class SettingsRepository {
  Future<String?> getGeminiApiKey();
  Future<void> saveGeminiApiKey(String apiKey);
  Future<void> clearGeminiApiKey();
  Future<bool> isByokEnabled();
  Future<void> setByokEnabled(bool enabled);
}
