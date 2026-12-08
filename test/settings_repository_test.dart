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

    test('should persist the assistant instruction', () async {
      expect(await settingsRepo.getAssistantInstruction(), isEmpty);
      await settingsRepo.setAssistantInstruction(' Namaku Pampam ');
      expect(await settingsRepo.getAssistantInstruction(), 'Namaku Pampam');
    });

    test(
      'clears Gemini key and BYOK flags stored by previous app versions',
      () async {
        FlutterSecureStorage.setMockInitialValues({
          'gemini_api_key': 'legacy-secret',
          'byok_enabled': 'true',
        });
        final legacySettings = SettingsRepositoryImpl();

        await legacySettings.clearLegacyGeminiSettings();

        final storage = const FlutterSecureStorage();
        expect(await storage.read(key: 'gemini_api_key'), isNull);
        expect(await storage.read(key: 'byok_enabled'), isNull);
      },
    );

    test('should read auto-confirm value saved with the legacy key', () async {
      FlutterSecureStorage.setMockInitialValues({
        'ai_auto_confirm_enabled': 'true',
      });
      settingsRepo = SettingsRepositoryImpl();

      expect(await settingsRepo.isAutoConfirmEnabled(), isTrue);
    });
  });
}
