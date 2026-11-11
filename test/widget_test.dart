import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/main.dart';

void main() {
  testWidgets('Dashboard renders UangMu brand and total balance card', (WidgetTester tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repository = WalletRepositoryImpl(database: db);

    await tester.pumpWidget(UangMuApp(walletRepository: repository));
    await tester.pumpAndSettle();

    expect(find.text('UangMu'), findsOneWidget);
    expect(find.text('Total Saldo Keseluruhan'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Tambahkan Dompet Pertama Kamu'), findsOneWidget);

    await db.close();
  });
}
