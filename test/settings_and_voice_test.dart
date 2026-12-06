import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';

class _FakeSettingsRepository implements SettingsRepository {
  String? _apiKey;
  bool _byokEnabled;
  bool _autoConfirmEnabled = false;
  AiPersona _persona;

  _FakeSettingsRepository({
    String? apiKey,
    bool byokEnabled = true,
    AiPersona persona = AiPersona.supportiveFriend,
  })  : _apiKey = apiKey,
        _byokEnabled = byokEnabled,
        _persona = persona;

  @override
  Future<void> clearGeminiApiKey() async => _apiKey = null;

  @override
  Future<String?> getGeminiApiKey() async => _apiKey;

  @override
  Future<bool> isByokEnabled() async => _byokEnabled;

  @override
  Future<void> saveGeminiApiKey(String apiKey) async => _apiKey = apiKey;

  @override
  Future<void> setByokEnabled(bool enabled) async => _byokEnabled = enabled;

  @override
  Future<AiPersona> getAiPersona() async => _persona;

  @override
  Future<bool> isAutoConfirmEnabled() async => _autoConfirmEnabled;

  @override
  Future<void> setAiPersona(AiPersona persona) async => _persona = persona;

  @override
  Future<void> setAutoConfirmEnabled(bool enabled) async =>
      _autoConfirmEnabled = enabled;
}

class _FakeCategoryRepository implements CategoryRepository {
  @override
  Future<List<CategoryModel>> getCategories(String type) async => const [];

  @override
  Stream<List<CategoryModel>> watchCategories(String type) =>
      Stream.value(const []);

  @override
  Future<CategoryModel> createCustomCategory({
    required String name,
    required String type,
    String? icon,
  }) async =>
      CategoryModel(
        id: 'cat_1',
        name: name,
        type: type,
        icon: icon ?? 'category',
        isCustom: true,
        createdAt: DateTime(2026),
      );

  @override
  Future<CategoryModel?> findCategoryByKeyword(String keyword, String type) async =>
      null;

  @override
  Future<void> initDefaultCategories() async {}
}

class _FakeAudioRecordingService implements AudioRecordingService {
  @override
  Future<void> cancelRecording() async {}
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> isRecording() async => false;
  @override
  Future<void> startRecording(String path) async {}
  @override
  Future<String?> stopRecording() async => null;
}

void main() {
  testWidgets('SettingsScreen hides API key input and guide when toggle is unchecked', (WidgetTester tester) async {
    final settingsRepo = _FakeSettingsRepository(byokEnabled: true);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(settingsRepository: settingsRepo),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_menu_assistant')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings_menu_reminder')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings_menu_assistant')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_api_key_field')), findsOneWidget);
    expect(find.text('Simpan Kunci'), findsOneWidget);
    expect(find.text('Cara Mendapatkan Kunci Gemini Gratis:'), findsOneWidget);

    // Toggle OFF -> API key field and guide disappear
    await tester.tap(find.byKey(const ValueKey('settings_byok_switch')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_api_key_field')), findsNothing);
    expect(find.text('Simpan Kunci'), findsNothing);
    expect(find.text('Cara Mendapatkan Kunci Gemini Gratis:'), findsNothing);

    // Toggle ON -> API key field and guide reappear
    await tester.tap(find.byKey(const ValueKey('settings_byok_switch')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_api_key_field')), findsOneWidget);
    expect(find.text('Simpan Kunci'), findsOneWidget);
    expect(find.text('Cara Mendapatkan Kunci Gemini Gratis:'), findsOneWidget);
  });

  testWidgets('VoiceAssistantBottomSheet warns when Gemini API key is missing', (WidgetTester tester) async {
    final missingKeyRepo = _FakeSettingsRepository(apiKey: null, byokEnabled: true);
    final parsingService = VoiceParsingService();
    final voiceService = GeminiVoiceService(
      settingsRepository: missingKeyRepo,
      parsingService: parsingService,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<CategoryRepository>.value(
          value: _FakeCategoryRepository(),
          child: BlocProvider(
            create: (_) => VoiceBloc(
              recordingService: _FakeAudioRecordingService(),
              geminiVoiceService: voiceService,
            ),
            child: Scaffold(
              body: VoiceAssistantBottomSheet(
                settingsRepository: missingKeyRepo,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('voice_missing_key_notice')), findsOneWidget);
    expect(find.text('Gemini API Key Belum Diisi'), findsOneWidget);
    expect(find.text('Ketuk untuk Mulai Bicara'), findsNothing);
  });

  testWidgets('VoiceAssistantBottomSheet enables mic when Gemini API key is set', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final validRepo = _FakeSettingsRepository(apiKey: 'AIzaSyTest123456', byokEnabled: true);
    final parsingService = VoiceParsingService();
    final voiceService = GeminiVoiceService(
      settingsRepository: validRepo,
      parsingService: parsingService,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<CategoryRepository>.value(
          value: _FakeCategoryRepository(),
          child: BlocProvider(
            create: (_) => VoiceBloc(
              recordingService: _FakeAudioRecordingService(),
              geminiVoiceService: voiceService,
            ),
            child: Scaffold(
              body: VoiceAssistantBottomSheet(
                settingsRepository: validRepo,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('voice_missing_key_notice')), findsNothing);
    expect(find.text('Ketuk untuk Mulai Bicara'), findsOneWidget);
  });

  testWidgets('SmoothModal.showSmoothBottomSheet applies backgroundColor and shape instead of staying transparent', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                SmoothModal.showSmoothBottomSheet(
                  context: context,
                  backgroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  builder: (_) => const SizedBox(
                    height: 160,
                    child: Center(child: Text('Edit Transaksi')),
                  ),
                );
              },
              child: const Text('Open Modal'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Modal'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Transaksi'), findsOneWidget);
    final material = tester.widget<Material>(
      find.ancestor(
        of: find.text('Edit Transaksi'),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.color == Colors.white,
        ),
      ).first,
    );
    expect(material.color, Colors.white);
    expect(
      material.shape,
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
  });

  testWidgets('SettingsScreen displays 3 AI personas and persists selection', (WidgetTester tester) async {
    final repo = _FakeSettingsRepository(apiKey: 'AIzaSyTest', byokEnabled: true);
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(settingsRepository: repo),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings_menu_assistant')));
    await tester.pumpAndSettle();

    expect(find.text('Kepribadian Asisten AI'), findsOneWidget);
    for (final persona in AiPersona.values) {
      expect(find.text(persona.label), findsOneWidget);
    }

    final strictCoachTile = find.byKey(const ValueKey('settings_persona_strictCoach'));
    await tester.ensureVisible(strictCoachTile);
    await tester.tap(strictCoachTile);
    await tester.pumpAndSettle();

    expect(await repo.getAiPersona(), AiPersona.strictCoach);
  });
}
