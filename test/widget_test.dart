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

    await db.close();
  });
}
