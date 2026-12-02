import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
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

  testWidgets('Dashboard renders +UangMu brand, total balance card, and toggles hide balance', (WidgetTester tester) async {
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

    expect(find.text('+UangMu'), findsOneWidget);
    expect(find.text('Total Saldo Keseluruhan'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Belum Ada Dompet'), findsOneWidget);

    // Test eye toggle for show/hide balance
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Rp ••••••••'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

    // Toggle back
    await tester.tap(find.byIcon(Icons.visibility_off_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);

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

    // Tapping center (+) directly opens manual transaction entry without speed dial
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
