import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsRepository', () {
    late SettingsRepository settingsRepo;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      settingsRepo = SettingsRepositoryImpl();
    });

    test('should return null when API key is not set', () async {
      final key = await settingsRepo.getGeminiApiKey();
      expect(key, isNull);
    });

    test('should save, retrieve and clear Gemini API key', () async {
      await settingsRepo.saveGeminiApiKey('AIzaSyTest12345');
      final retrieved = await settingsRepo.getGeminiApiKey();
      expect(retrieved, 'AIzaSyTest12345');

      await settingsRepo.clearGeminiApiKey();
      final afterClear = await settingsRepo.getGeminiApiKey();
      expect(afterClear, isNull);
    });

    test('should manage BYOK enabled state properly', () async {
      final initial = await settingsRepo.isByokEnabled();
      expect(initial, isFalse);

      await settingsRepo.setByokEnabled(true);
      final enabled = await settingsRepo.isByokEnabled();
      expect(enabled, isTrue);

      await settingsRepo.setByokEnabled(false);
      final disabled = await settingsRepo.isByokEnabled();
      expect(disabled, isFalse);
    });

    test(
      'should default AI persona to supportiveFriend and persist updates',
      () async {
        expect(await settingsRepo.getAiPersona(), AiPersona.supportiveFriend);

        await settingsRepo.setAiPersona(AiPersona.strictCoach);
        expect(await settingsRepo.getAiPersona(), AiPersona.strictCoach);

        await settingsRepo.setAiPersona(AiPersona.professionalConcise);
        expect(
          await settingsRepo.getAiPersona(),
          AiPersona.professionalConcise,
        );
      },
    );

    test('should manage auto-confirm toggle', () async {
      expect(await settingsRepo.isAutoConfirmEnabled(), isFalse);
      await settingsRepo.setAutoConfirmEnabled(true);
      expect(await settingsRepo.isAutoConfirmEnabled(), isTrue);
      await settingsRepo.setAutoConfirmEnabled(false);
      expect(await settingsRepo.isAutoConfirmEnabled(), isFalse);
    });

    test('should read auto-confirm value saved with the legacy key', () async {
      FlutterSecureStorage.setMockInitialValues({
        'ai_auto_confirm_enabled': 'true',
      });
      settingsRepo = SettingsRepositoryImpl();

      expect(await settingsRepo.isAutoConfirmEnabled(), isTrue);
    });
  });
}
