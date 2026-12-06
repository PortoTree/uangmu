import 'dart:async';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/analytics/presentation/screens/statistics_screen.dart';
import 'package:uangmu/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/transaction/domain/models/transaction_model.dart';
import 'package:uangmu/features/transaction/domain/repositories/transaction_repository.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_event.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/data/services/voice_chat_storage.dart';
import 'package:uangmu/features/voice/domain/models/ai_persona.dart';
import 'package:uangmu/features/voice/domain/models/parsed_voice_result.dart';
import 'package:uangmu/features/voice/domain/models/voice_parsing_context.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_visual_cards.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_event.dart';
import 'package:uangmu/features/investment/presentation/screens/investment_screen.dart';
import 'package:uangmu/features/market/domain/models/market_asset.dart';
import 'package:uangmu/features/market/domain/repositories/market_repository.dart';
import 'package:uangmu/features/market/presentation/bloc/market_bloc.dart';
import 'package:uangmu/features/notification/presentation/screens/notification_screen.dart';
import 'package:uangmu/features/reminder/data/services/reminder_storage.dart';
import 'package:uangmu/features/reminder/presentation/screens/reminder_screen.dart';
import 'package:uangmu/features/reminder/presentation/screens/reminder_settings_screen.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/voice/domain/models/voice_chat_message.dart';
import 'package:uangmu/main.dart';

class _FakeMarketRepository implements MarketRepository {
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
  final ParsedVoiceResult Function(
    String transcript,
    VoiceParsingContext context,
  )?
  responder;
  final Future<ParsedVoiceResult> Function(
    String transcript,
    VoiceParsingContext context,
  )?
  asyncResponder;

  _FakeGeminiVoiceService({
    required super.settingsRepository,
    required super.parsingService,
    this.responder,
    this.asyncResponder,
  });

  @override
  Future<ParsedVoiceResult> processTextPrompt(
    String transcript, {
    required VoiceParsingContext context,
  }) async {
    if (asyncResponder != null) {
      return asyncResponder!(transcript, context);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (responder != null) {
      return responder!(transcript, context);
    }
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
          resolvedWalletId: context.wallets.isNotEmpty
              ? context.wallets.first.id
              : null,
          resolvedCategoryId: 'cat_makanan',
          resolvedDate: DateTime(2026, 12, 2),
        ),
      ],
    );
  }
}

class _TrackingTransactionRepository extends TransactionRepositoryImpl {
  final Completer<List<TransactionModel>> firstRangeQuery = Completer();

  _TrackingTransactionRepository({required super.database});

  @override
  Future<List<TransactionModel>> queryTransactions({
    DateTime? startDate,
    DateTime? endDate,
    String? walletId,
    String? categoryId,
    String? type,
    String? keyword,
    int limit = 200,
  }) async {
    final transactions = await super.queryTransactions(
      startDate: startDate,
      endDate: endDate,
      walletId: walletId,
      categoryId: categoryId,
      type: type,
      keyword: keyword,
      limit: limit,
    );
    if (startDate != null && endDate != null && !firstRangeQuery.isCompleted) {
      firstRangeQuery.complete(transactions);
    }
    return transactions;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Statistics refreshes range results and includes fractional seconds at month end',
    (tester) async {
      final now = DateTime.now();
      final monthEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 500);
      final database = AppDatabase(NativeDatabase.memory());
      final walletRepository = WalletRepositoryImpl(database: database);
      final categoryRepository = CategoryRepositoryImpl(database: database);
      final transactionRepository = _TrackingTransactionRepository(
        database: database,
      );
      await categoryRepository.initDefaultCategories();
      await walletRepository.createWallet(
        name: 'Cash/Tunai',
        type: 'cash',
        initialBalance: 100000,
      );
      final wallet = (await walletRepository.getWallets()).single;
      final transactionBloc = TransactionBloc(
        transactionRepository: transactionRepository,
        categoryRepository: categoryRepository,
      );
      addTearDown(transactionBloc.close);
      addTearDown(database.close);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
          home: RepositoryProvider<TransactionRepository>.value(
            value: transactionRepository,
            child: BlocProvider<TransactionBloc>.value(
              value: transactionBloc,
              child: const StatisticsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await transactionRepository.firstRangeQuery.future;
      await tester.pumpAndSettle();
      expect(find.text('Belum Ada Transaksi'), findsOneWidget);

      await transactionRepository.createTransaction(
        walletId: wallet.id,
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 12500,
        notes: 'Kopi setelah statistik dibuka',
        transactionDate: monthEnd,
      );
      await tester.pumpAndSettle();

      expect(find.text('Kopi setelah statistik dibuka'), findsOneWidget);
      await tester.tap(find.text('Bulan Ini'));
      await tester.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
    },
  );

  testWidgets(
    'Repro manual AddTransactionBottomSheet on 360x720 phone screen with keyboard',
    (WidgetTester tester) async {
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

      await tester.pumpWidget(
        UangMuApp(
          walletRepository: walletRepo,
          categoryRepository: categoryRepo,
          transactionRepository: txRepo,
          settingsRepository: settingsRepo,
          geminiVoiceService: voiceService,
          audioRecordingService: _FakeAudioService(),
        ),
      );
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
    },
  );

  testWidgets(
    'Repro Voice AI Edit Transaksi modal type switch & keyboard on 360x720',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      FlutterSecureStorage.setMockInitialValues({
        'gemini_api_key': 'AIzaSyTestKey123',
        'byok_enabled': 'true',
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final chatStorage = VoiceChatStorage(prefs: prefs);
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
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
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
                          builder: (_) => VoiceAssistantBottomSheet(
                            settingsRepository: settingsRepo,
                            chatStorage: chatStorage,
                          ),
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

      // Empty chat shows green voice pill in user area and collapsed minimalist shortcut handle
      expect(
        find.byKey(const ValueKey('voice_empty_chat_pill')),
        findsOneWidget,
      );
      expect(find.text('Ketuk untuk Mulai Bicara'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('voice_shortcut_handle')),
        findsOneWidget,
      );
      expect(find.text('+ Pesan khusus'), findsNothing);

      // Send text to parse
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Makan siang 25rb');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      // Immediately shows user chat bubble, hides empty-chat voice pill, and shows no spinner
      expect(find.text('Makan siang 25rb'), findsOneWidget);
      expect(find.byKey(const ValueKey('voice_empty_chat_pill')), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 transaksi'), findsOneWidget);
      expect(find.text('Makan siang'), findsOneWidget);

      // Expanding shortcut overlay must NOT push chat bubbles
      final bubblePosBefore = tester.getTopLeft(find.text('Makan siang 25rb'));
      await tester.tap(find.byKey(const ValueKey('voice_shortcut_handle')));
      await tester.pumpAndSettle();
      expect(find.text('+ Pesan khusus'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Makan siang 25rb')), bubblePosBefore);

      // Collapse shortcut overlay cleanly
      await tester.tap(find.byKey(const ValueKey('voice_shortcut_handle')));
      await tester.pumpAndSettle();
      expect(find.text('+ Pesan khusus'), findsNothing);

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

      // Chat MUST remain open after saving, showing 'Sudah Tersimpan ✓'
      expect(find.text('Sudah Tersimpan ✓'), findsOneWidget);
      expect(find.textContaining('Konfirmasi & Simpan'), findsNothing);

      final wallets = await walletRepo.getWallets();
      expect(wallets.first.balance, 1025000);

      // Dismiss sheet via tapping outside top barrier and reopen -> history persists
      await tester.tapAt(const Offset(180, 25));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Voice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Makan siang 25rb'), findsOneWidget);
      expect(find.text('Sudah Tersimpan ✓'), findsOneWidget);
      expect(find.textContaining('Konfirmasi & Simpan'), findsNothing);
      expect(find.byKey(const ValueKey('voice_empty_chat_pill')), findsNothing);

      // Refresh requires confirmation dialog before clearing history
      await tester.tap(find.byKey(const ValueKey('voice_refresh_chat_button')));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Riwayat Chat?'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('voice_confirm_reset_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Makan siang 25rb'), findsNothing);
      expect(
        find.byKey(const ValueKey('voice_empty_chat_pill')),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets(
    'Voice chat shortcut add, edit, delete, and max 6 limit persisted',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      FlutterSecureStorage.setMockInitialValues({
        'gemini_api_key': 'AIzaSyTestKey123',
        'byok_enabled': 'true',
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final chatStorage = VoiceChatStorage(prefs: prefs);
      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await settingsRepo.saveGeminiApiKey('AIzaSyTestKey123');
      await settingsRepo.setByokEnabled(true);

      final voiceService = _FakeGeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: VoiceParsingService(),
      );
      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: voiceService,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo);
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      );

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
              home: Scaffold(
                body: VoiceAssistantBottomSheet(
                  settingsRepository: settingsRepo,
                  chatStorage: chatStorage,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapsed initially -> drag up handle to expand vertical shortcut cards
      expect(find.text('+ Pesan khusus'), findsNothing);
      await tester.drag(
        find.byKey(const ValueKey('voice_shortcut_handle')),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();

      // Starts with 3 defaults + [+ Pesan khusus] at bottom
      expect(find.text('+ Pesan khusus'), findsOneWidget);

      // Edit the first default shortcut via pencil icon
      final editFirstBtn = find.byKey(const ValueKey('shortcut_edit_0'));
      await tester.ensureVisible(editFirstBtn);
      await tester.tap(editFirstBtn);
      await tester.pumpAndSettle();
      expect(find.text('Edit Pesan Khusus'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('shortcut_close_button')),
        findsOneWidget,
      );
      expect(find.text('Batal'), findsNothing);

      // Hapus must be positioned immediately to the left of Simpan
      final deleteRect = tester.getRect(
        find.byKey(const ValueKey('shortcut_delete_button')),
      );
      final saveRect = tester.getRect(
        find.byKey(const ValueKey('shortcut_save_button')),
      );
      expect(deleteRect.right, lessThanOrEqualTo(saveRect.left));

      // Simulate soft keyboard -> popup must stay completely inside visible viewport above keyboard
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final dialogRect = tester.getRect(find.byType(Dialog));
      expect(dialogRect.top, greaterThanOrEqualTo(0));
      expect(dialogRect.bottom, lessThanOrEqualTo(420));

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('shortcut_text_field')),
        'Ngopi 20rb pakai QRIS',
      );
      await tester.tap(find.byKey(const ValueKey('shortcut_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Ngopi 20rb pakai QRIS'), findsOneWidget);

      // Add 3 more shortcuts to reach maximum 6 -> [+ Pesan khusus] hides
      for (var i = 1; i <= 3; i++) {
        final addBtn = find.byKey(const ValueKey('voice_add_shortcut_button'));
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('shortcut_text_field')),
          'Pesan ekstra $i',
        );
        await tester.tap(find.byKey(const ValueKey('shortcut_save_button')));
        await tester.pumpAndSettle();
      }

      expect(
        find.byKey(const ValueKey('voice_add_shortcut_button')),
        findsNothing,
      );
      expect((await chatStorage.loadShortcuts()).length, 6);

      // Delete first shortcut -> drops to 5 -> [+ Pesan khusus] reappears
      await tester.ensureVisible(editFirstBtn);
      await tester.tap(editFirstBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('shortcut_delete_button')));
      await tester.pumpAndSettle();

      expect((await chatStorage.loadShortcuts()).length, 5);
      expect(find.text('Ngopi 20rb pakai QRIS'), findsNothing);
      final addBtnAfterDelete = find.byKey(
        const ValueKey('voice_add_shortcut_button'),
      );
      await tester.ensureVisible(addBtnAfterDelete);
      expect(addBtnAfterDelete, findsOneWidget);

      // Tapping a shortcut card sends prompt and auto-collapses the overlay
      await tester.ensureVisible(find.byKey(const ValueKey('shortcut_card_0')));
      await tester.tap(find.text('Makan siang 25rb pakai SeaBank'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.byKey(const ValueKey('voice_add_shortcut_button')),
        findsNothing,
      );
      expect(find.text('Makan siang 25rb pakai SeaBank'), findsOneWidget);

      await tester.pumpAndSettle();
      await db.close();
    },
  );

  testWidgets(
    'Copilot chat UI: persona switcher, CashflowSummaryCard, Swap/Pindah transfer, follow-up chip, and mutation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      FlutterSecureStorage.setMockInitialValues({
        'gemini_api_key': 'AIzaSyTestKey123',
        'byok_enabled': 'true',
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final chatStorage = VoiceChatStorage(prefs: prefs);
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
      await walletRepo.createWallet(
        name: 'GoPay',
        type: 'ewallet',
        initialBalance: 0,
      );
      final wallets = await walletRepo.getWallets();
      final permata = wallets.firstWhere((w) => w.name == 'Permata Bank');
      final gopay = wallets.firstWhere((w) => w.name == 'GoPay');

      await txRepo.createTransaction(
        walletId: permata.id,
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 50000,
        notes: 'Sate Ayam',
        transactionDate: DateTime.now(),
      );

      AiPersona? capturedPersona;
      final voiceService = _FakeGeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: VoiceParsingService(),
        responder: (transcript, ctx) {
          capturedPersona = ctx.persona;
          if (transcript.contains('Pindahin')) {
            return ParsedVoiceResult(
              rawTranscript: transcript,
              intent: VoiceIntent.transferWallet,
              conversationalResponse: 'Konfirmasi pindah saldo?',
              transfer: ParsedTransferItem(
                sourceWalletHint: 'Permata Bank',
                targetWalletHint: 'GoPay',
                resolvedSourceWalletId: permata.id,
                resolvedTargetWalletId: gopay.id,
                amount: 200000,
                notes: 'Isi saldo GoPay',
                resolvedDate: DateTime(2026, 12, 4),
              ),
            );
          }
          if (transcript.contains('Hapus')) {
            final targetTx = ctx.recentTransactions.firstWhere(
              (t) => t.notes == 'Sate Ayam',
            );
            return ParsedVoiceResult(
              rawTranscript: transcript,
              intent: VoiceIntent.deleteTransaction,
              conversationalResponse: 'Hapus transaksi Sate Ayam ini?',
              mutation: ParsedTransactionMutation(
                isDelete: true,
                targetTransactionId: targetTx.id,
                targetSummary: 'Sate Ayam (Rp 50.000)',
                originalAmount: 50000,
                originalNotes: 'Sate Ayam',
              ),
            );
          }
          return const ParsedVoiceResult(
            rawTranscript: 'Cek kondisi keuanganku',
            intent: VoiceIntent.financialQuery,
            conversationalResponse: 'Pengeluaran bulan ini Rp 50.000.',
            visualCard: AiVisualCardData(
              type: AiVisualCardType.cashflowSummary,
              title: 'Ringkasan Cashflow Bulan Ini',
              totalIncome: 0,
              totalExpense: 50000,
              netCashflow: -50000,
            ),
            suggestedFollowups: ['Pindahin 200rb ke GoPay'],
          );
        },
      );

      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: voiceService,
        transactionRepository: txRepo,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      )..add(const LoadTransactionsEvent());

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
              BlocProvider.value(value: voiceBloc),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: VoiceAssistantBottomSheet(
                  settingsRepository: settingsRepo,
                  chatStorage: chatStorage,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Switch persona via header pill
      await tester.tap(find.byKey(const ValueKey('voice_persona_pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AiPersona.strictCoach.label));
      await tester.pumpAndSettle();
      expect(await settingsRepo.getAiPersona(), AiPersona.strictCoach);

      // 2. Ask financial query -> renders CashflowSummaryCard + follow-up chip
      await tester.enterText(find.byType(TextField), 'Cek kondisi keuanganku');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(capturedPersona, AiPersona.strictCoach);
      expect(find.byType(CashflowSummaryCard), findsOneWidget);
      expect(find.text('Pindahin 200rb ke GoPay'), findsOneWidget);

      // 3. Tap follow-up chip -> Swap/Pindah TransferConfirmationCard -> Confirm
      await tester.tap(find.text('Pindahin 200rb ke GoPay'));
      await tester.pumpAndSettle();
      expect(find.byType(TransferConfirmationCard), findsOneWidget);
      await tester.tap(find.text('Konfirmasi Swap/Pindah'));
      await tester.pumpAndSettle();
      expect(find.text('Swap/Pindah Tersimpan ✓'), findsOneWidget);

      final afterTransferWallets = await walletRepo.getWallets();
      expect(
        afterTransferWallets.firstWhere((w) => w.id == permata.id).balance,
        750000,
      );
      expect(
        afterTransferWallets.firstWhere((w) => w.id == gopay.id).balance,
        200000,
      );

      // 4. Delete transaction via mutation card
      await tester.enterText(find.byType(TextField), 'Hapus sate ayam');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(MutationConfirmationCard), findsOneWidget);
      await tester.tap(find.text('Hapus Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Transaksi Dihapus ✓'), findsOneWidget);

      final afterDeleteWallets = await walletRepo.getWallets();
      expect(
        afterDeleteWallets.firstWhere((w) => w.id == permata.id).balance,
        800000,
      );

      await db.close();
    },
  );

  testWidgets(
    'Voice chat avatar, fullscreen drag/toggle replacing settings icon, multi-line follow-up pills, and draft persistence',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'byok_enabled': 'true',
        'gemini_api_key': 'FAKE_KEY',
      });

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();
      await walletRepo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 500000,
      );

      const longFollowup =
          'Bandingkan pengeluaran makanan minggu ini dengan minggu sebelumnya secara rinci';

      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: _FakeGeminiVoiceService(
          settingsRepository: settingsRepo,
          parsingService: VoiceParsingService(),
          responder: (transcript, ctx) => ParsedVoiceResult(
            rawTranscript: transcript,
            intent: VoiceIntent.financialAdvice,
            conversationalResponse: 'Ini ringkasan analisis keuanganmu.',
            suggestedFollowups: const [longFollowup],
          ),
        ),
        transactionRepository: txRepo,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      )..add(const LoadTransactionsEvent());
      const chatStorage = VoiceChatStorage();

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
              BlocProvider.value(value: voiceBloc),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (btnCtx) => ElevatedButton(
                    key: const ValueKey('open_chat_btn'),
                    onPressed: () => SmoothModal.showSmoothBottomSheet(
                      context: btnCtx,
                      isScrollControlled: true,
                      enableDrag: false,
                      backgroundColor: Colors.transparent,
                      builder: (_) => VoiceAssistantBottomSheet(
                        settingsRepository: settingsRepo,
                        chatStorage: chatStorage,
                      ),
                    ),
                    child: const Text('Buka Chat'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('open_chat_btn')));
      await tester.pumpAndSettle();

      // 1. AI bubble uses asisten-room.png and header replaces settings with fullscreen toggle
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/images/asisten-room.png',
        ),
        findsAtLeastNWidgets(1),
      );
      expect(find.byIcon(Icons.settings_outlined), findsNothing);
      expect(
        find.byKey(const ValueKey('voice_fullscreen_toggle_button')),
        findsOneWidget,
      );

      // Normal height < 720
      final sheetBeforeFullscreen = tester.getRect(
        find.byType(VoiceAssistantBottomSheet),
      );
      expect(sheetBeforeFullscreen.height, lessThan(700));

      // 2. Tap fullscreen icon -> expands to 720 full height
      await tester.tap(
        find.byKey(const ValueKey('voice_fullscreen_toggle_button')),
      );
      await tester.pumpAndSettle();
      final sheetAtFullscreen = tester.getRect(
        find.byType(VoiceAssistantBottomSheet),
      );
      expect(sheetAtFullscreen.height, closeTo(720, 1.0));
      expect(find.byIcon(Icons.fullscreen_exit_rounded), findsOneWidget);

      // 3. Drag down from fullscreen -> shrinks back to normal (~612) without closing modal
      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsOneWidget);
      expect(
        tester.getRect(find.byType(VoiceAssistantBottomSheet)).height,
        lessThan(700),
      );

      // 4. Drag up from normal -> expands back to fullscreen
      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(VoiceAssistantBottomSheet)).height,
        closeTo(720, 1.0),
      );

      // 5. Long follow-up pill wraps multi-line cleanly without truncation
      await tester.enterText(find.byType(TextField), 'Evaluasi belanjaku');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      final pillTextFinder = find.text(longFollowup);
      expect(pillTextFinder, findsOneWidget);
      expect(tester.getSize(pillTextFinder).height, greaterThan(28));

      // 6. Type draft text, close modal completely, reopen -> draft still preserved
      await tester.enterText(find.byType(TextField), 'catatan draft kopi');
      await tester.pump();
      // Drag down twice: fullscreen -> normal -> close
      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, 120),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsNothing);

      await tester.tap(find.byKey(const ValueKey('open_chat_btn')));
      await tester.pumpAndSettle();
      final reopenedField = tester.widget<TextField>(find.byType(TextField));
      expect(reopenedField.controller?.text, 'catatan draft kopi');

      await db.close();
    },
  );

  testWidgets(
    'Background AI processing keeps running on modal close, shows top toast, and tap reopens chat with reply',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'byok_enabled': 'true',
        'gemini_api_key': 'FAKE_KEY',
      });

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();
      await walletRepo.createWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 600000,
      );

      final pendingReply = Completer<ParsedVoiceResult>();
      final geminiService = _FakeGeminiVoiceService(
        settingsRepository: settingsRepo,
        parsingService: VoiceParsingService(),
        asyncResponder: (transcript, ctx) => pendingReply.future,
      );

      await tester.pumpWidget(
        UangMuApp(
          walletRepository: walletRepo,
          categoryRepository: categoryRepo,
          transactionRepository: txRepo,
          settingsRepository: settingsRepo,
          geminiVoiceService: geminiService,
          audioRecordingService: _FakeAudioService(),
        ),
      );
      await tester.pumpAndSettle();

      // Open AI assistant sheet via floating AI button
      await tester.tap(
        find.byKey(const ValueKey('floating_ai_assistant_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsOneWidget);

      // Send prompt while reply stays pending, then close sheet via drag down
      await tester.enterText(
        find.byType(TextField),
        'Berapa saldo aku sekarang?',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 50));

      await tester.drag(
        find.byKey(const ValueKey('voice_header_drag_area')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsNothing);

      // Complete AI processing in background -> top toast appears
      pendingReply.complete(
        const ParsedVoiceResult(
          rawTranscript: 'Berapa saldo aku sekarang?',
          intent: VoiceIntent.financialQuery,
          conversationalResponse:
              'Total saldo kamu saat ini Rp 600.000 di SeaBank.',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final toastFinder = find.byKey(
        const ValueKey('ai_background_result_toast'),
      );
      expect(toastFinder, findsOneWidget);
      expect(tester.getTopLeft(toastFinder).dy, lessThan(120));
      expect(
        find.textContaining('Total saldo kamu saat ini Rp 600.000'),
        findsOneWidget,
      );

      // Tap toast -> reopens chat room with saved AI reply bubble
      await tester.tap(toastFinder);
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsOneWidget);
      expect(
        find.text('Total saldo kamu saat ini Rp 600.000 di SeaBank.'),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets(
    'Voice chat auto-scrolls to latest bottom message when opened with existing history',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'byok_enabled': 'true',
        'gemini_api_key': 'FAKE_KEY',
      });

      const chatStorage = VoiceChatStorage();
      final history = <VoiceChatMessage>[
        for (int i = 1; i <= 16; i++)
          VoiceChatMessage(
            id: 'hist_$i',
            role: i.isOdd ? VoiceChatRole.user : VoiceChatRole.ai,
            text: i == 1
                ? 'Pesan lama #1'
                : (i == 16
                      ? 'Pesan terbaru #16'
                      : 'Isi riwayat obrolan panjang ke-$i untuk mengisi ruang layar obrolan agar bisa discroll penuh.'),
          ),
      ];
      await chatStorage.saveMessages(history);

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();

      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: _FakeGeminiVoiceService(
          settingsRepository: settingsRepo,
          parsingService: VoiceParsingService(),
        ),
        transactionRepository: txRepo,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      )..add(const LoadTransactionsEvent());

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
              BlocProvider.value(value: voiceBloc),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: VoiceAssistantBottomSheet(
                  settingsRepository: settingsRepo,
                  chatStorage: chatStorage,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pesan terbaru #16'), findsOneWidget);
      final latestRect = tester.getRect(find.text('Pesan terbaru #16'));
      expect(latestRect.bottom, lessThanOrEqualTo(720));
      expect(latestRect.top, greaterThanOrEqualTo(0));
      expect(find.text('Pesan lama #1'), findsNothing);

      await db.close();
    },
  );

  testWidgets(
    'Floating greeting bubble, empty Pengingat, Pasar label without Target Saya, and Statistics category popup',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();
      await walletRepo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 500000,
      );
      final bca = (await walletRepo.getWallets()).first;
      await txRepo.createTransaction(
        walletId: bca.id,
        categoryId: 'cat_makanan',
        type: 'expense',
        amount: 45000,
        notes: 'Bakso Malang',
        transactionDate: DateTime(2026, 12, 4),
      );

      // 1. Floating greeting bubble on MainNavigationScreen appears and closes on X
      await tester.pumpWidget(
        UangMuApp(
          walletRepository: walletRepo,
          categoryRepository: categoryRepo,
          transactionRepository: txRepo,
          settingsRepository: settingsRepo,
          geminiVoiceService: _FakeGeminiVoiceService(
            settingsRepository: settingsRepo,
            parsingService: VoiceParsingService(),
          ),
          audioRecordingService: _FakeAudioService(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('assistant_greeting_bubble')),
        findsOneWidget,
      );
      expect(find.text('Hai, aku asisten keuanganmu'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('assistant_greeting_close_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('assistant_greeting_bubble')),
        findsNothing,
      );

      // 2. StatisticsScreen card tap shows category popup
      await tester.tap(find.text('Statistik'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('top_mover_card_Makanan & Minuman')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('statistics_category_popup')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('statistics_category_popup')),
          matching: find.text('Bakso Malang'),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('statistics_category_popup')),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );
      await tester.pumpAndSettle();

      // 3. ReminderScreen starts empty without dummy items
      await tester.pumpWidget(const MaterialApp(home: ReminderScreen()));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reminders_empty_state')),
        findsOneWidget,
      );
      expect(find.text('Tagihan Listrik PLN'), findsNothing);

      // 4. InvestmentScreen shows "Pasar" and removes "Target Saya"
      final marketRepo = _FakeMarketRepository();
      await tester.pumpWidget(
        RepositoryProvider<MarketRepository>.value(
          value: marketRepo,
          child: BlocProvider(
            create: (_) => MarketBloc(repository: marketRepo),
            child: const MaterialApp(home: InvestmentScreen()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Pasar'), findsOneWidget);
      expect(find.text('Pasar & Investasi'), findsNothing);
      expect(find.text('Target Saya'), findsNothing);

      await db.close();
    },
  );

  testWidgets(
    'Chat bubble timestamps, auto-expanding 3-line input hiding mic, Settings menu, Reminder slide modal & real notifications',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'byok_enabled': 'true',
        'gemini_api_key': 'FAKE_KEY',
      });

      const chatStorage = VoiceChatStorage();
      final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2));
      final oldTs = DateTime(
        twoDaysAgo.year,
        twoDaysAgo.month,
        twoDaysAgo.day,
        21,
        22,
      );
      final nowTs = DateTime.now();
      await chatStorage.saveMessages([
        VoiceChatMessage(
          id: 'old_msg',
          role: VoiceChatRole.user,
          text: 'Pesan lama dua hari lalu',
          createdAt: oldTs,
        ),
        VoiceChatMessage(
          id: 'today_msg',
          role: VoiceChatRole.ai,
          text: 'Balasan hari ini',
          createdAt: nowTs,
        ),
      ]);

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();

      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: _FakeGeminiVoiceService(
          settingsRepository: settingsRepo,
          parsingService: VoiceParsingService(),
        ),
        transactionRepository: txRepo,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      )..add(const LoadTransactionsEvent());

      // 1. Timestamps + reverse direct bottom + expanding 3-line input hiding mic icon
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
              BlocProvider.value(value: voiceBloc),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: VoiceAssistantBottomSheet(
                  settingsRepository: settingsRepo,
                  chatStorage: chatStorage,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Old message (> 1 day) shows day + dd/MM/yy  HH.mm; today shows HH.mm only
      const days = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu',
      ];
      final expectedOldDay = days[(oldTs.weekday - 1).clamp(0, 6)];
      final expectedTodayTime =
          '${nowTs.hour.toString().padLeft(2, '0')}.${nowTs.minute.toString().padLeft(2, '0')}';
      expect(find.textContaining('$expectedOldDay, '), findsOneWidget);
      expect(find.textContaining('21.22'), findsOneWidget);
      expect(find.text(expectedTodayTime), findsOneWidget);

      // Mic visible when empty, hidden when typing, and TextField supports maxLines=3
      expect(
        find.byKey(const ValueKey('voice_composer_mic_button')),
        findsOneWidget,
      );
      final tfBefore = tester.widget<TextField>(find.byType(TextField));
      expect(tfBefore.maxLines, 3);
      final widthEmpty = tester.getSize(find.byType(TextField)).width;

      await tester.enterText(
        find.byType(TextField),
        'Baris satu\nBaris dua\nBaris tiga',
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('voice_composer_mic_button')),
        findsNothing,
      );
      final widthWithText = tester.getSize(find.byType(TextField)).width;
      expect(widthWithText, greaterThan(widthEmpty));

      // 2. SettingsScreen menu has Pengaturan asisten & Atur pengingat
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(settingsRepository: settingsRepo)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan asisten'), findsOneWidget);
      expect(find.text('Atur pengingat'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings_menu_reminder')));
      await tester.pumpAndSettle();
      expect(find.byType(ReminderSettingsScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('reminder_h1_switch')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reminder_hari_h_switch')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('sound_option_notif_0')),
        findsOneWidget,
      );

      // 3. ReminderScreen removes daily toggle, has header settings icon, opens slide modal & populates NotificationScreen
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(key: UniqueKey(), home: const ReminderScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pengingat Catat Harian'), findsNothing);
      expect(
        find.byKey(const ValueKey('reminder_settings_button')),
        findsOneWidget,
      );

      await tester.tap(find.text('Tambah Tagihan'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('add_reminder_bottom_sheet')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('reminder_frequency_dropdown')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('reminder_title_field')),
        'Bayar Kos',
      );
      await tester.enterText(
        find.byKey(const ValueKey('reminder_amount_field')),
        '1200000',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('save_reminder_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save_reminder_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('add_reminder_bottom_sheet')),
        findsNothing,
      );
      expect(find.text('Bayar Kos'), findsWidgets);

      // 4. NotificationScreen now shows real notification created from reminder
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(key: UniqueKey(), home: const NotificationScreen()),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('notifications_empty_state')),
        findsNothing,
      );
      expect(find.text('Pengingat: Bayar Kos (Rp 1.200.000)'), findsOneWidget);
      expect(
        find.text('H-1 Pengingat: Bayar Kos (Rp 1.200.000)'),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets(
    'Smart Reminder UI supports spending limit & low balance, and AI Copilot creates reminders',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'byok_enabled': 'true',
        'gemini_api_key': 'FAKE_KEY',
      });

      final db = AppDatabase(NativeDatabase.memory());
      final walletRepo = WalletRepositoryImpl(database: db);
      final categoryRepo = CategoryRepositoryImpl(database: db);
      final txRepo = TransactionRepositoryImpl(database: db);
      final settingsRepo = SettingsRepositoryImpl();
      await categoryRepo.initDefaultCategories();
      await walletRepo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 500000,
      );

      final voiceBloc = VoiceBloc(
        recordingService: _FakeAudioService(),
        geminiVoiceService: _FakeGeminiVoiceService(
          settingsRepository: settingsRepo,
          parsingService: VoiceParsingService(),
          responder: (transcript, ctx) => ParsedVoiceResult(
            rawTranscript: transcript,
            intent: VoiceIntent.createReminder,
            conversationalResponse:
                'Oke, aku buatkan batas jajan Rp 500.000/bulan.',
            reminder: ParsedReminderDraft(
              reminderType: 'spending_limit',
              title: 'Batas Jajan Makanan',
              amount: 500000,
              frequency: 'monthly',
              resolvedCategoryId: 'cat_makanan',
              resolvedCategoryName: 'Makanan & Minuman',
              resolvedScheduledAt: DateTime(2026, 12, 10, 9, 0),
            ),
          ),
        ),
        transactionRepository: txRepo,
      );
      final walletBloc = WalletBloc(walletRepository: walletRepo)
        ..add(const LoadWalletsEvent());
      final txBloc = TransactionBloc(
        transactionRepository: txRepo,
        categoryRepository: categoryRepo,
      )..add(const LoadTransactionsEvent());

      // 1. AI Copilot creates & activates spending_limit reminder
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
              BlocProvider.value(value: voiceBloc),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: VoiceAssistantBottomSheet(
                  settingsRepository: settingsRepo,
                  chatStorage: const VoiceChatStorage(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Ingetin kalau jajan bulan ini lewat 500rb',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(ReminderConfirmationCard), findsOneWidget);
      expect(find.text('Batas Jajan Makanan'), findsOneWidget);
      await tester.tap(find.text('Aktifkan Pengingat'));
      await tester.pumpAndSettle();
      expect(find.text('Pengingat Aktif ✓'), findsOneWidget);

      final saved = await const ReminderStorage().loadReminders();
      expect(saved.length, 1);
      expect(saved.first.type, ReminderType.spendingLimit);
      expect(saved.first.amount, 500000);

      // 2. ReminderScreen shows "Pengingat Keuangan", auto overspending monitor & live rule card
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
            RepositoryProvider<TransactionRepository>.value(value: txRepo),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: walletBloc),
              BlocProvider.value(value: txBloc),
            ],
            child: MaterialApp(key: UniqueKey(), home: const ReminderScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pengingat Keuangan'), findsOneWidget);
      expect(find.text('Batas Jajan Makanan'), findsOneWidget);
      expect(find.textContaining('Deteksi Boros'), findsOneWidget);

      await db.close();
    },
  );
}
