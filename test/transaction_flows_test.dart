import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_event.dart';
import 'package:uangmu/main.dart';

class _FakeAudioService implements AudioRecordingService {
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

class _FakeGeminiVoiceService extends GeminiVoiceService {
  _FakeGeminiVoiceService({
    required super.settingsRepository,
    required super.parsingService,
  });

  @override
  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return ParsedVoiceResult(
      rawTranscript: transcript,
      intent: VoiceIntent.recordTransaction,
      transactions: [
        ParsedTransactionItem(
          type: TransactionType.expense,
          amount: 25000,
          notes: 'Makan siang',
          categoryHint: 'Makanan & Minuman',
          walletHint: 'Permata Bank',
          resolvedWalletId: context.wallets.isNotEmpty ? context.wallets.first.id : null,
          resolvedCategoryId: 'cat_makanan',
          resolvedDate: DateTime(2026, 12, 2),
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Repro manual AddTransactionBottomSheet on 360x720 phone screen with keyboard', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    final walletRepo = WalletRepositoryImpl(database: db);
    final categoryRepo = CategoryRepositoryImpl(database: db);
    final txRepo = TransactionRepositoryImpl(database: db);
    final settingsRepo = SettingsRepositoryImpl();
    await categoryRepo.initDefaultCategories();
    await walletRepo.createWallet(
      name: 'Permata Bank Account',
      type: 'bank',
      initialBalance: 10000000,
      isDefault: true,
    );

    final voiceService = _FakeGeminiVoiceService(
      settingsRepository: settingsRepo,
      parsingService: VoiceParsingService(),
    );

    await tester.pumpWidget(UangMuApp(
      walletRepository: walletRepo,
      categoryRepository: categoryRepo,
      transactionRepository: txRepo,
      settingsRepository: settingsRepo,
      geminiVoiceService: voiceService,
      audioRecordingService: _FakeAudioService(),
    ));
    await tester.pumpAndSettle();

    // Open AddTransactionBottomSheet
    await tester.tap(find.byKey(const ValueKey('nav_add_manual_button')));
    await tester.pumpAndSettle();

    // Enter amount 50000 via custom keypad
    await tester.tap(find.text('5'));
    await tester.tap(find.text('0'));
    await tester.tap(find.text('000'));
    await tester.pump();

    // Switch type Pengeluaran -> Pemasukan -> Pengeluaran
    await tester.tap(find.text('Pemasukan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengeluaran'));
    await tester.pumpAndSettle();

    // Tap Catatan and open software keyboard (viewInsets bottom = 280)
    await tester.enterText(find.byType(TextFormField).first, 'Beli kopi');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Pengeluaran'));
    await tester.pumpAndSettle();

    final wallets = await walletRepo.getWallets();
    expect(wallets.first.balance, 9950000);
    final txs = await txRepo.getRecentTransactions();
    expect(txs.length, 1);
    expect(txs.first.notes, 'Beli kopi');

    await db.close();
  });

  testWidgets('Repro Voice AI Edit Transaksi modal type switch & keyboard on 360x720', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    FlutterSecureStorage.setMockInitialValues({
      'gemini_api_key': 'AIzaSyTestKey123',
      'byok_enabled': 'true',
    });
    final db = AppDatabase(NativeDatabase.memory());
    final walletRepo = WalletRepositoryImpl(database: db);
    final categoryRepo = CategoryRepositoryImpl(database: db);
    final txRepo = TransactionRepositoryImpl(database: db);
    final settingsRepo = SettingsRepositoryImpl();
    await settingsRepo.saveGeminiApiKey('AIzaSyTestKey123');
    await settingsRepo.setByokEnabled(true);
    await categoryRepo.initDefaultCategories();
    await walletRepo.createWallet(
      name: 'Permata Bank',
      type: 'bank',
      initialBalance: 1000000,
      isDefault: true,
    );

    final voiceService = _FakeGeminiVoiceService(
      settingsRepository: settingsRepo,
      parsingService: VoiceParsingService(),
    );
    final voiceBloc = VoiceBloc(
      recordingService: _FakeAudioService(),
      geminiVoiceService: voiceService,
    );
    final walletBloc = WalletBloc(walletRepository: walletRepo)..add(const LoadWalletsEvent());
    final txBloc = TransactionBloc(
      transactionRepository: txRepo,
      categoryRepository: categoryRepo,
    )..add(const LoadTransactionsEvent());

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: walletBloc),
            BlocProvider.value(value: txBloc),
            BlocProvider.value(value: voiceBloc),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      SmoothModal.showSmoothBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => VoiceAssistantBottomSheet(settingsRepository: settingsRepo),
                      );
                    },
                    child: const Text('Open Voice'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Voice'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    // Sheet height should be tall (85% of 720dp = 612dp)
    final sheetSize = tester.getSize(find.byType(VoiceAssistantBottomSheet));
    expect(sheetSize.height, greaterThanOrEqualTo(580));

    // Send text to parse
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Makan siang 25rb');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();

    // Immediately shows user chat bubble and typing indicator — never a spinner
    expect(find.text('Makan siang 25rb'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 transaksi'), findsOneWidget);
    expect(find.text('Makan siang'), findsOneWidget);

    // Open Edit Transaksi modal
    await tester.tap(find.text('Makan siang'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Transaksi'), findsOneWidget);

    // Switch type from Pengeluaran to Pemasukan inside Edit modal
    await tester.tap(find.text('Pemasukan'));
    await tester.pumpAndSettle();

    // Simulate soft keyboard while inside Edit Transaksi modal
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Konfirmasi & Simpan'));
    await tester.pumpAndSettle();

    final wallets = await walletRepo.getWallets();
    expect(wallets.first.balance, 1025000);

    await db.close();
  });
}
