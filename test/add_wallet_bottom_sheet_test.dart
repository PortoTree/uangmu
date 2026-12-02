import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/core/widgets/custom_numeric_keypad.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/widgets/add_wallet_bottom_sheet.dart';

class FakeWalletRepository implements WalletRepository {
  final List<WalletModel> wallets = [];
  final _controller = StreamController<List<WalletModel>>.broadcast();

  @override
  Stream<List<WalletModel>> watchWallets() => _controller.stream;

  @override
  Future<List<WalletModel>> getWallets() async => List.unmodifiable(wallets);

  @override
  Future<WalletModel?> getDefaultWallet() async =>
      wallets.isNotEmpty ? wallets.first : null;

  @override
  Future<void> createWallet({
    required String name,
    required String type,
    double initialBalance = 0.0,
    double? targetAmount,
    bool isDefault = false,
  }) async {
    final now = DateTime.now();
    wallets.add(
      WalletModel(
        id: 'w_${wallets.length + 1}',
        name: name,
        type: type,
        balance: initialBalance,
        targetAmount: targetAmount,
        isDefault: isDefault,
        createdAt: now,
        updatedAt: now,
      ),
    );
    _controller.add(List.unmodifiable(wallets));
  }

  @override
  Future<void> updateBalance(String walletId, double newBalance) async {}

  @override
  Future<void> setDefaultWallet(String walletId) async {}

  @override
  Future<void> deleteWallet(String walletId) async {}

  void dispose() {
    _controller.close();
  }
}

Widget _wrapSheet(FakeWalletRepository repo) {
  return MaterialApp(
    home: Scaffold(
      body: BlocProvider(
        create: (_) => WalletBloc(walletRepository: repo),
        child: const AddWalletBottomSheet(),
      ),
    ),
  );
}

void main() {
  testWidgets('Tunai hides name input and defaults wallet name to Cash/Tunai', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(_wrapSheet(repo));
    await tester.pumpAndSettle();

    // Default 'Tunai' hides manual name field and shows Cash/Tunai badge
    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Cash/Tunai'), findsOneWidget);

    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'Cash/Tunai');
    expect(repo.wallets.first.type, 'cash');

    repo.dispose();
  });

  testWidgets('Bank and E-Wallet open inset Dialog brand picker without manual text field', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(_wrapSheet(repo));
    await tester.pumpAndSettle();

    // Tap 'Bank' chip -> inset picker button appears
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();

    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Pilih Bank'), findsOneWidget);

    await tester.tap(find.text('Pilih Bank'));
    await tester.pumpAndSettle();

    // Verify Dialog's inner Material card has horizontal inset margin (>= 24px from screen edges)
    final dialogCardRect = tester.getRect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Material),
      ).first,
    );
    expect(dialogCardRect.left, greaterThanOrEqualTo(24.0));
    expect(dialogCardRect.right, lessThanOrEqualTo(800.0 - 24.0));

    expect(find.text('BCA'), findsOneWidget);
    await tester.ensureVisible(find.text('Mandiri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mandiri'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'Mandiri');
    expect(repo.wallets.first.type, 'bank');

    repo.dispose();
  });

  testWidgets('E-Wallet opens inset Dialog brand picker without manual text field', (WidgetTester tester) async {
    final repo = FakeWalletRepository();
    await tester.pumpWidget(_wrapSheet(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('E-Wallet'));
    await tester.pumpAndSettle();

    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Pilih E-Wallet'), findsOneWidget);
    await tester.tap(find.text('Pilih E-Wallet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GoPay'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'GoPay');
    expect(repo.wallets.first.type, 'ewallet');

    repo.dispose();
  });

  testWidgets('Tabungan uses in-app CustomNumericKeypad for Target Tabungan and closes system focus', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(_wrapSheet(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tabungan'));
    await tester.pumpAndSettle();

    // Enter name in manual TextFormField (focuses field)
    final nameField = find.widgetWithText(TextFormField, 'Nama Dompet / Akun');
    expect(nameField, findsOneWidget);
    await tester.enterText(nameField, 'Tabungan Liburan');
    await tester.pump();

    // Tap Target Tabungan field -> unfocuses text field and opens CustomNumericKeypad
    await tester.tap(find.byKey(const ValueKey('keypad_field_target')));
    await tester.pumpAndSettle();

    expect(find.byType(CustomNumericKeypad), findsOneWidget);

    // Enter 5.000.000 via CustomNumericKeypad
    await tester.ensureVisible(find.text('5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.ensureVisible(find.text('000'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('000'));
    await tester.pump();
    await tester.tap(find.text('000'));
    await tester.pump();

    await tester.ensureVisible(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'Tabungan Liburan');
    expect(repo.wallets.first.type, 'savings');
    expect(repo.wallets.first.targetAmount, 5000000.0);

    repo.dispose();
  });
}
