import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/config/backend_config.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/account/presentation/screens/account_screen.dart';
import 'package:uangmu/features/auth/domain/repositories/auth_repository.dart';
import 'package:uangmu/features/auth/presentation/screens/account_auth_screen.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_proxy_client.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_state.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';

class _FakeSettingsRepository implements SettingsRepository {
  bool _autoConfirmEnabled = false;
  AiPersona _persona;
  String _assistantInstruction = '';

  _FakeSettingsRepository({AiPersona persona = AiPersona.supportiveFriend})
    : _persona = persona;

  @override
  Future<AiPersona> getAiPersona() async => _persona;

  @override
  Future<bool> isAutoConfirmEnabled() async => _autoConfirmEnabled;

  @override
  Future<void> setAiPersona(AiPersona persona) async => _persona = persona;

  @override
  Future<void> setAutoConfirmEnabled(bool enabled) async =>
      _autoConfirmEnabled = enabled;

  @override
  Future<String> getAssistantInstruction() async => _assistantInstruction;

  @override
  Future<void> setAssistantInstruction(String instruction) async =>
      _assistantInstruction = instruction;
}

class _FakeAuthRepository implements AuthRepository {
  AuthAccount? account;
  Object? signInError;

  @override
  bool get isConfigured => true;

  @override
  AuthAccount? get currentAccount => account;

  @override
  Stream<AuthAccount?> get authChanges => Stream.value(account);

  @override
  Future<AuthAccount> ensureGuestSession() async {
    return account ??= const AuthAccount(
      id: 'guest',
      email: null,
      isAnonymous: true,
      isEmailVerified: false,
    );
  }

  @override
  Future<String?> getAccessToken() async => 'test-token';

  @override
  Future<void> startEmailRegistration({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {}

  @override
  Future<void> resendEmailCode(String email) async {}

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final error = signInError;
    if (error != null) throw error;
    account = AuthAccount(
      id: 'signed-in',
      email: email,
      isAnonymous: false,
      isEmailVerified: true,
    );
  }

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {}

  @override
  Future<void> signOutToGuest() async {
    account = null;
  }
}

class _DelayedAssistantInstructionSettingsRepository
    extends _FakeSettingsRepository {
  final instructionStarted = Completer<void>();
  final instructionGate = Completer<void>();

  @override
  Future<String> getAssistantInstruction() async {
    if (!instructionStarted.isCompleted) instructionStarted.complete();
    await instructionGate.future;
    return '';
  }
}

class _EmptyMarketRepository implements MarketRepository {
  @override
  Future<List<MarketAsset>> getMarketHighlights() async => const [];

  @override
  Future<List<MarketAsset>> getAllAssets() async => const [];

  @override
  Future<List<MarketAsset>> getAssetsByCategory(
    MarketCategory category,
  ) async => const [];

  @override
  Future<MarketAsset?> getAssetDetail(
    String symbol, {
    MarketTimeRange range = MarketTimeRange.oneDay,
  }) async => null;
}

class _EmptyWalletRepository implements WalletRepository {
  @override
  Stream<List<WalletModel>> watchWallets() => Stream.value(const []);

  @override
  Future<List<WalletModel>> getWallets() async => const [];

  @override
  Future<WalletModel?> getDefaultWallet() async => null;

  @override
  Future<void> createWallet({
    required String name,
    required String type,
    double initialBalance = 0,
    double? targetAmount,
    bool isDefault = false,
  }) async {}

  @override
  Future<void> updateBalance(String walletId, double newBalance) async {}

  @override
  Future<void> updateWallet({
    required String walletId,
    required String name,
    required String type,
    required double balance,
    double? targetAmount,
  }) async {}

  @override
  Future<void> setDefaultWallet(String walletId) async {}

  @override
  Future<void> reorderWallets(List<String> walletIds) async {}

  @override
  Future<void> deleteWallet(String walletId) async {}
}

class _PendingGeminiVoiceService extends GeminiVoiceService {
  final pendingResult = Completer<ParsedVoiceResult>();
  final requestStartedSignal = Completer<void>();
  bool requestStarted = false;

  _PendingGeminiVoiceService()
    : super(
        parsingService: VoiceParsingService(),
        proxyClient: GeminiProxyClient(
          endpoint: Uri.parse('https://example.supabase.co/functions/v1/test'),
          publishableKey: 'test-key',
          accessTokenProvider: () async => null,
        ),
      );

  @override
  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) {
    requestStarted = true;
    if (!requestStartedSignal.isCompleted) requestStartedSignal.complete();
    return pendingResult.future;
  }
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
  }) async => CategoryModel(
    id: 'cat_1',
    name: name,
    type: type,
    icon: icon ?? 'category',
    isCustom: true,
    createdAt: DateTime(2026),
  );

  @override
  Future<CategoryModel?> findCategoryByKeyword(
    String keyword,
    String type,
  ) async => null;

  @override
  Future<void> initDefaultCategories() async {}

  @override
  Future<void> updateCategory({
    required String categoryId,
    required String name,
  }) async {}

  @override
  Future<void> deleteCategory(String categoryId) async {}

  @override
  Stream<List<CategoryRuleModel>> watchCategoryRules(String parentCategoryId) =>
      Stream.value(const []);

  @override
  Future<List<CategoryRuleModel>> getCategoryRules(
    String parentCategoryId,
  ) async => const [];

  @override
  Future<List<CategoryRuleModel>> getAllCategoryRules() async => const [];

  @override
  Future<CategoryRuleModel> createCategoryRule({
    required String parentCategoryId,
    required String label,
    required double nominal,
    required String period,
    required String type,
  }) async => throw UnsupportedError('Not used in this test');

  @override
  Future<void> updateCategoryRule({
    required String ruleId,
    required String label,
    required double nominal,
    required String period,
  }) async {}

  @override
  Future<void> deleteCategoryRule(String ruleId) async {}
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
  testWidgets('SettingsScreen keeps backup and removes the account entry', (
    WidgetTester tester,
  ) async {
    final settingsRepo = _FakeSettingsRepository();

    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settingsRepository: settingsRepo)),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('settings_menu_assistant')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings_menu_reminder')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('settings_menu_account')), findsNothing);
    expect(find.byKey(const ValueKey('settings_menu_backup')), findsOneWidget);
    expect(find.byKey(const ValueKey('account_quota_info')), findsNothing);
    expect(find.textContaining('Kuota guest 5 prompt'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('settings_menu_assistant')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_api_key_field')), findsNothing);
    expect(find.text('Gemini API Key'), findsNothing);
    expect(
      find.byKey(const ValueKey('settings_assistant_instruction')),
      findsOneWidget,
    );
  });

  testWidgets('account card labels guest and opens auth without quota banner', (
    tester,
  ) async {
    final settingsRepo = _FakeSettingsRepository();
    final authRepo = _FakeAuthRepository()
      ..account = const AuthAccount(
        id: 'guest',
        email: '',
        isAnonymous: true,
        isEmailVerified: false,
      );

    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(
          settingsRepository: settingsRepo,
          authRepository: authRepo,
          showAppBar: false,
        ),
      ),
    );

    expect(find.text('Akun tamu'), findsOneWidget);
    expect(find.byKey(const ValueKey('account_quota_info')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('account_profile_card_tap')));
    await tester.pumpAndSettle();
    expect(find.text('Akun Temansly'), findsOneWidget);
    expect(find.text('Mode tamu'), findsNothing);
  });

  testWidgets('auth form explains invalid email and wrong password', (
    tester,
  ) async {
    final authRepo = _FakeAuthRepository()
      ..signInError = Exception('Invalid login credentials');

    await tester.pumpWidget(
      MaterialApp(home: AccountAuthScreen(repository: authRepo)),
    );

    await tester.enterText(
      find.byKey(const ValueKey('account_email_field')),
      'bukan-email',
    );
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Format email belum benar. Periksa kembali alamat emailmu.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('account_email_field')),
      'user@example.com',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Email atau password salah. Periksa kembali lalu coba lagi.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Buat akun baru'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'short');
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Password harus terdiri dari minimal 8 karakter.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.enterText(find.byType(TextField).at(2), 'password321');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Ulangi password dengan benar.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(2), 'password123');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('account_verification_code_field')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('account_verification_code_field')),
      '123',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Masukkan kode verifikasi 6 digit dari email.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'VoiceAssistantBottomSheet explains when the server gateway is not configured',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final settingsRepo = _FakeSettingsRepository();
      final parsingService = VoiceParsingService();
      final voiceService = GeminiVoiceService(
        parsingService: parsingService,
        proxyClient: GeminiProxyClient(
          endpoint: Uri.parse(
            'https://example.supabase.co/functions/v1/gemini-proxy',
          ),
          publishableKey: 'test-key',
          accessTokenProvider: () async => null,
        ),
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
                  settingsRepository: settingsRepo,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('voice_missing_key_notice')),
        findsOneWidget,
      );
      expect(find.text('Layanan Asisten Belum Tersedia'), findsOneWidget);
      expect(find.text('Ketuk untuk Mulai Bicara'), findsNothing);
    },
  );

  testWidgets(
    'text prompt keeps processing when chat closes during context loading',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final settingsRepo = _DelayedAssistantInstructionSettingsRepository();
      final voiceService = _PendingGeminiVoiceService();
      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioRecordingService(),
        geminiVoiceService: voiceService,
      );
      final walletBloc = WalletBloc(walletRepository: _EmptyWalletRepository());
      addTearDown(voiceBloc.close);
      addTearDown(walletBloc.close);

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SettingsRepository>.value(value: settingsRepo),
            RepositoryProvider<CategoryRepository>.value(
              value: _FakeCategoryRepository(),
            ),
            RepositoryProvider<MarketRepository>.value(
              value: _EmptyMarketRepository(),
            ),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider<VoiceBloc>.value(value: voiceBloc),
              BlocProvider<WalletBloc>.value(value: walletBloc),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => VoiceAssistantBottomSheet(
                            settingsRepository: settingsRepo,
                            initialMode: 'text',
                          ),
                        );
                      },
                      child: const Text('Open chat'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open chat'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Berapa saldo aku sekarang?',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 50));
      await settingsRepo.instructionStarted.future;

      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsNothing);

      settingsRepo.instructionGate.complete();
      await tester.pump(const Duration(milliseconds: 50));
      expect(voiceService.requestStarted, isTrue);
      voiceService.pendingResult.complete(
        const ParsedVoiceResult(
          rawTranscript: 'Berapa saldo aku sekarang?',
          intent: VoiceIntent.unknown,
          conversationalResponse: 'Permintaan tetap diproses.',
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    },
    skip: !BackendConfig.isSupabaseConfigured,
  );

  testWidgets(
    'daily prompt limit is rendered as an assistant chat bubble',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final settingsRepo = _FakeSettingsRepository();
      final voiceService = _PendingGeminiVoiceService();
      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioRecordingService(),
        geminiVoiceService: voiceService,
      );
      final walletBloc = WalletBloc(walletRepository: _EmptyWalletRepository());
      addTearDown(voiceBloc.close);
      addTearDown(walletBloc.close);

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SettingsRepository>.value(value: settingsRepo),
            RepositoryProvider<CategoryRepository>.value(
              value: _FakeCategoryRepository(),
            ),
            RepositoryProvider<MarketRepository>.value(
              value: _EmptyMarketRepository(),
            ),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider<VoiceBloc>.value(value: voiceBloc),
              BlocProvider<WalletBloc>.value(value: walletBloc),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => VoiceAssistantBottomSheet(
                            settingsRepository: settingsRepo,
                            initialMode: 'text',
                          ),
                        );
                      },
                      child: const Text('Open chat'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open chat'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Lanjut ngobrol');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 50));
      await voiceService.requestStartedSignal.future;
      voiceService.pendingResult.completeError(
        const GeminiProxyException(
          code: 'PROMPT_QUOTA_EXHAUSTED',
          message: 'Jatah hari ini sudah digunakan.',
          statusCode: 429,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(dailyPromptLimitMessage), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsNothing);
    },
    skip: !BackendConfig.isSupabaseConfigured,
  );

  testWidgets(
    'SmoothModal.showSmoothBottomSheet applies backgroundColor and shape instead of staying transparent',
    (WidgetTester tester) async {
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
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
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
        find
            .ancestor(
              of: find.text('Edit Transaksi'),
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.color == Colors.white,
              ),
            )
            .first,
      );
      expect(material.color, Colors.white);
      expect(
        material.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      );
    },
  );

  testWidgets('SettingsScreen displays 3 AI personas and persists selection', (
    WidgetTester tester,
  ) async {
    final repo = _FakeSettingsRepository();
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(settingsRepository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings_menu_assistant')));
    await tester.pumpAndSettle();

    expect(find.text('Kepribadian Asisten AI'), findsOneWidget);
    for (final persona in AiPersona.values) {
      expect(find.text(persona.label), findsOneWidget);
    }

    final strictCoachTile = find.byKey(
      const ValueKey('settings_persona_strictCoach'),
    );
    await tester.ensureVisible(strictCoachTile);
    await tester.tap(strictCoachTile);
    await tester.pumpAndSettle();

    expect(await repo.getAiPersona(), AiPersona.strictCoach);
  });
}
