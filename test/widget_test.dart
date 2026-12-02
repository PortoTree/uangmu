import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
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

  testWidgets('Home blue backdrop, transparent-to-solid header, Patungan quick menu, Statistik category icon, Notifikasi/Akun tabs work', (WidgetTester tester) async {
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

    await tester.pumpWidget(UangMuApp(
      walletRepository: walletRepository,
      categoryRepository: categoryRepository,
      transactionRepository: transactionRepository,
      settingsRepository: settingsRepository,
      geminiVoiceService: geminiService,
      audioRecordingService: recordingService,
    ));
    await tester.pumpAndSettle();

    // Persistent header replaces "+UangMu" and "Total Saldo Keseluruhan" card
    expect(find.text('+UangMu'), findsNothing);
    expect(find.text('Total Saldo Keseluruhan'), findsNothing);
    expect(find.byKey(const ValueKey('header_home_logo_button')), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);

    // Home top header starts transparent with white balance text over blue backdrop
    expect(find.byKey(const ValueKey('home_blue_backdrop')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_quick_menu_card')), findsOneWidget);
    final headerContainer = tester.widget<Container>(
      find.byKey(const ValueKey('persistent_header_container')),
    );
    expect((headerContainer.decoration as BoxDecoration).color, Colors.transparent);
    final headerText = tester.widget<Text>(
      find.byKey(const ValueKey('header_total_balance_text')),
    );
    expect(headerText.style?.color, Colors.white);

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
    expect(find.text('Investasi'), findsOneWidget);
    expect(find.text('Kategori'), findsNothing);
    expect(find.text('Belum Ada Dompet'), findsOneWidget);

    // Tap Patungan shortcut -> opens PatunganScreen and splits bill accurately
    await tester.tap(find.text('Patungan'));
    await tester.pumpAndSettle();
    expect(find.byType(PatunganScreen), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('patungan_bill_input')), '200000');
    await tester.pumpAndSettle();
    expect(find.text('Rp 100.000'), findsWidgets);
    await tester.ensureVisible(find.byKey(const ValueKey('patungan_add_member_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('patungan_add_member_button')));
    await tester.tap(find.byKey(const ValueKey('patungan_add_member_button')));
    await tester.pumpAndSettle();
    expect(find.text('Rp 50.000'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Bottom navigation tabs: Home, Statistik, (+), Notifikasi, Akun
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Statistik'), findsOneWidget);
    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Akun'), findsOneWidget);

    // Test eye toggle in persistent header
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('header_balance_visibility_button')));
    await tester.pumpAndSettle();

    expect(find.text('Rp ••••••••'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

    // Toggle back
    await tester.tap(find.byKey(const ValueKey('header_balance_visibility_button')));
    await tester.pumpAndSettle();

    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);

    // Switch to Statistik tab -> circular category icon button on right of title opens CategoryScreen
    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    expect(find.text('Statistik & Analisis'), findsOneWidget);
    expect(find.byKey(const ValueKey('stats_category_button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stats_category_button')));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    // Switch to Notifikasi tab -> persistent header stays, Pemberitahuan shows
    await tester.tap(find.text('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Pemberitahuan'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);

    // Switch to Akun tab -> profile card, Pusat Bantuan, Pengaturan, Tentang, Logout
    await tester.tap(find.byKey(const ValueKey('nav_account_tab')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account_profile_card')), findsOneWidget);
    expect(find.text('Pusat Bantuan'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Tentang'), findsOneWidget);
    expect(find.byKey(const ValueKey('account_logout_button')), findsOneWidget);

    // Tap header logo -> triggers back to Home
    await tester.tap(find.byKey(const ValueKey('header_home_logo_button')));
    await tester.pumpAndSettle();
    expect(find.text('Patungan'), findsOneWidget);
    expect(find.text('Belum Ada Dompet'), findsOneWidget);

    // Verify draggable floating AI assistant button starts bottom-right and moves freely on drag
    final assistantFinder = find.byKey(const ValueKey('floating_ai_assistant_button'));
    expect(assistantFinder, findsOneWidget);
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

    // Close manual sheet and tap floating AI assistant button -> opens VoiceAssistantBottomSheet
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(assistantFinder);
    await tester.pumpAndSettle();
    expect(find.byType(VoiceAssistantBottomSheet), findsOneWidget);

    await db.close();
  });
}
