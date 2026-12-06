import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/features/category/presentation/screens/category_screen.dart';
import 'package:uangmu/features/patungan/presentation/screens/patungan_screen.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/category/data/repositories/category_repository_impl.dart';
import 'package:uangmu/features/transaction/data/repositories/transaction_repository_impl.dart';
import 'package:uangmu/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:uangmu/features/voice/domain/services/voice_parsing_service.dart';
import 'package:uangmu/features/voice/data/services/gemini_voice_service.dart';
import 'package:uangmu/features/voice/data/services/audio_recording_service.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/main.dart';

class FakeAudioRecordingService implements AudioRecordingService {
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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Home has transparent header with logo only, hero balance+cards, generous bottom padding, and other tabs show total balance in header',
    (WidgetTester tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase(NativeDatabase.memory());
      final walletRepository = WalletRepositoryImpl(database: db);
      final categoryRepository = CategoryRepositoryImpl(database: db);
      final transactionRepository = TransactionRepositoryImpl(database: db);
      final settingsRepository = SettingsRepositoryImpl();
      final parsingService = VoiceParsingService();
      final geminiService = GeminiVoiceService(
        settingsRepository: settingsRepository,
        parsingService: parsingService,
      );
      final recordingService = FakeAudioRecordingService();

      await categoryRepository.initDefaultCategories();

      await tester.pumpWidget(
        UangMuApp(
          walletRepository: walletRepository,
          categoryRepository: categoryRepository,
          transactionRepository: transactionRepository,
          settingsRepository: settingsRepository,
          geminiVoiceService: geminiService,
          audioRecordingService: recordingService,
        ),
      );
      await tester.pumpAndSettle();

      // Home hides the top header bar so Hero content starts directly at the top
      expect(find.text('+UangMu'), findsNothing);
      expect(
        find.byKey(const ValueKey('persistent_header_container')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('header_home_logo_button')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('header_total_balance_text')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('header_balance_visibility_button')),
        findsNothing,
      );

      // Total balance + eye icon live inside Hero section on Home above Dompet Utama & Saldo Lainnya cards
      final heroBalance = find.byKey(const ValueKey('home_hero_total_balance'));
      final primaryCard = find.byKey(
        const ValueKey('primary_wallet_balance_card'),
      );
      final otherCard = find.byKey(
        const ValueKey('other_wallets_balance_card'),
      );
      expect(heroBalance, findsOneWidget);
      expect(tester.getTopLeft(heroBalance).dy, lessThan(24));
      expect(primaryCard, findsOneWidget);
      expect(otherCard, findsOneWidget);
      expect(
        tester.getTopLeft(heroBalance).dy,
        lessThan(tester.getTopLeft(primaryCard).dy),
      );
      expect(
        tester.getTopLeft(primaryCard).dx,
        lessThan(tester.getTopLeft(otherCard).dx),
      );
      expect(
        find.byKey(const ValueKey('home_total_balance_text')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home_balance_visibility_button')),
        findsOneWidget,
      );
      expect(
        find.text('Rp 0'),
        findsNWidgets(3),
      ); // Hero + Dompet Utama + Saldo Lainnya

      // Verify generous bottom padding on Home above bottom nav dock
      final homeScroll = find.descendant(
        of:
            find
                .byKey(const ValueKey('home_blue_backdrop'))
                .evaluate()
                .isNotEmpty
            ? find.byType(SingleChildScrollView).first
            : find.byType(SingleChildScrollView).first,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Padding &&
              w.padding is EdgeInsets &&
              (w.padding as EdgeInsets).bottom >= 188.0,
        ),
      );
      expect(homeScroll, findsOneWidget);

      // Create wallets and verify Hero total vs primary vs non-primary balance breakdown
      expect(find.text('Belum Ada Dompet'), findsOneWidget);
      await walletRepository.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 1000000,
        isDefault: true,
      );
      await walletRepository.createWallet(
        name: 'GoPay',
        type: 'ewallet',
        initialBalance: 250000,
      );
      await walletRepository.createWallet(
        name: 'Cash/Tunai',
        type: 'cash',
        initialBalance: 150000,
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: heroBalance, matching: find.text('Rp 1.400.000')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: primaryCard, matching: find.text('Rp 1.000.000')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: otherCard, matching: find.text('Rp 400.000')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: otherCard, matching: find.text('2 dompet lainnya')),
        findsOneWidget,
      );

      // Scroll Home down -> header stays hidden and tapping Home tab resets nicely
      await tester.drag(
        find.byKey(const ValueKey('home_quick_menu_card')),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('persistent_header_container')),
        findsNothing,
      );
      await tester.drag(
        find.byKey(const ValueKey('home_quick_menu_card')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();

      // Test eye toggle inside Home Hero hides Hero, Dompet Utama & Saldo Lainnya
      expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('home_balance_visibility_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rp ••••••••'), findsAtLeast(3));
      expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

      // Toggle back visible
      await tester.tap(
        find.byKey(const ValueKey('home_balance_visibility_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: heroBalance, matching: find.text('Rp 1.400.000')),
        findsOneWidget,
      );

      // Quick menu shortcuts in Home body: "Menu" title + Patungan instead of Kategori
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home_quick_menu_card')),
          matching: find.text('Menu'),
        ),
        findsOneWidget,
      );
      expect(find.text('Kalkulator'), findsOneWidget);
      expect(find.text('Pengingat'), findsOneWidget);
      expect(find.text('Patungan'), findsOneWidget);
      expect(find.text('Pasar'), findsOneWidget);
      expect(find.text('Kategori'), findsNothing);

      // All 4 menus have red info icon; tapping shows "Coming soon" popup without navigating away
      expect(
        find.byKey(const ValueKey('menu_info_kalkulator')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('menu_info_pengingat')), findsOneWidget);
      expect(find.byKey(const ValueKey('menu_info_patungan')), findsOneWidget);
      expect(find.byKey(const ValueKey('menu_info_pasar')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('menu_info_kalkulator')));
      await tester.pump();
      expect(find.text('Coming soon'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home_quick_menu_card')),
        findsOneWidget,
      );

      // Tap Patungan shortcut -> opens PatunganScreen and splits bill accurately
      await tester.tap(find.text('Patungan'));
      await tester.pumpAndSettle();
      expect(find.byType(PatunganScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('patungan_bill_input')),
        '200000',
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp 100.000'), findsWidgets);
      await tester.ensureVisible(
        find.byKey(const ValueKey('patungan_add_member_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('patungan_add_member_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('patungan_add_member_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp 50.000'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Statistik tab -> header now displays total balance + eye icon with AppColors.background
      await tester.tap(find.text('Statistik'));
      await tester.pumpAndSettle();
      final statsHeaderContainer = tester.widget<Container>(
        find.byKey(const ValueKey('persistent_header_container')),
      );
      expect(
        (statsHeaderContainer.decoration as BoxDecoration).color,
        AppColors.background,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('persistent_header_container')),
          matching: find.text('Rp 1.400.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('header_balance_visibility_button')),
        findsOneWidget,
      );
      expect(find.text('Statistik & Analisis'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('stats_category_button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('stats_category_button')));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryScreen), findsOneWidget);
      expect(find.byType(GridView), findsNothing);
      expect(find.byType(ListView), findsWidgets);
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tambah kategori').first);
      await tester.tap(find.text('Tambah kategori').first);
      await tester.pumpAndSettle();
      expect(find.text('Tambah kategori'), findsWidgets);
      expect(find.text('Nama kategori'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();

      // Switch to Notifikasi tab -> persistent header continues showing total balance + clean empty state
      await tester.tap(find.text('Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Pemberitahuan'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notifications_empty_state')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('persistent_header_container')),
          matching: find.text('Rp 1.400.000'),
        ),
        findsOneWidget,
      );

      // Switch to Akun tab -> profile card, Pusat Bantuan, Pengaturan, Tentang, Logout + header balance
      await tester.tap(find.byKey(const ValueKey('nav_account_tab')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account_profile_card')),
        findsOneWidget,
      );
      expect(find.text('Pusat Bantuan'), findsOneWidget);
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Tentang'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('account_logout_button')),
        findsOneWidget,
      );

      // Tap header logo -> triggers back to Home (and total balance leaves header back to Hero)
      await tester.tap(find.byKey(const ValueKey('header_home_logo_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('header_total_balance_text')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('home_total_balance_text')),
        findsOneWidget,
      );
      expect(find.text('Patungan'), findsOneWidget);

      final tabPages = find.byType(PageView);
      final pageWidth = tester.getSize(tabPages).width;
      await tester.drag(tabPages, Offset(-pageWidth * 0.8, 0));
      await tester.pumpAndSettle();
      expect(find.text('Statistik & Analisis'), findsOneWidget);
      await tester.drag(tabPages, Offset(pageWidth * 0.8, 0));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home_total_balance_text')),
        findsOneWidget,
      );

      // Verify draggable floating AI assistant button starts bottom-right and moves freely on drag
      final assistantFinder = find.byKey(
        const ValueKey('floating_ai_assistant_button'),
      );
      expect(assistantFinder, findsOneWidget);
      expect(tester.getSize(assistantFinder), const Size(78, 78));
      final initialPos = tester.getTopLeft(assistantFinder);
      expect(initialPos.dx, greaterThan(600));
      expect(initialPos.dy, greaterThan(350));

      await tester.drag(assistantFinder, const Offset(-120, -140));
      await tester.pumpAndSettle();
      final movedPos = tester.getTopLeft(assistantFinder);
      expect(movedPos.dx, lessThan(initialPos.dx));
      expect(movedPos.dy, lessThan(initialPos.dy));

      // Tapping center (+) directly opens manual transaction entry
      await tester.tap(find.byKey(const ValueKey('nav_add_manual_button')));
      await tester.pumpAndSettle();
      expect(find.text('Catat Transaksi Manual'), findsOneWidget);
      expect(find.text('Perintah Suara [AI ✨]'), findsNothing);

      // Close manual sheet and tap floating AI assistant button -> opens VoiceAssistantBottomSheet with missing API key notice
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(assistantFinder);
      await tester.pumpAndSettle();
      expect(find.byType(VoiceAssistantBottomSheet), findsOneWidget);
      expect(
        find.byKey(const ValueKey('voice_missing_key_notice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('voice_open_settings_button')),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets('Startup splash shows chat greeting and opens PIN setup', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});

    final db = AppDatabase(NativeDatabase.memory());
    final walletRepository = WalletRepositoryImpl(database: db);
    final categoryRepository = CategoryRepositoryImpl(database: db);
    final transactionRepository = TransactionRepositoryImpl(database: db);
    final settingsRepository = SettingsRepositoryImpl();
    await categoryRepository.initDefaultCategories();
    final parsingService = VoiceParsingService();

    await tester.pumpWidget(
      UangMuApp(
        walletRepository: walletRepository,
        categoryRepository: categoryRepository,
        transactionRepository: transactionRepository,
        settingsRepository: settingsRepository,
        geminiVoiceService: GeminiVoiceService(
          settingsRepository: settingsRepository,
          parsingService: parsingService,
        ),
        audioRecordingService: FakeAudioRecordingService(),
        enablePinLock: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('startup_horizontal_logo')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('startup_assistant_avatar')),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Hai, aku asisten keuanganmu, cukup bilang saja, aku yang mencatatnya',
      ),
      findsOneWidget,
    );
    expect(find.text('Buka aplikasi'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('startup_open_app_button')));
    await tester.pumpAndSettle();
    expect(find.text('Buat PIN Keamanan'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await db.close();
  });
}
