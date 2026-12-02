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

    // Default 'Tunai' hides manual name field, shows Cash/Tunai badge, and hides removed 'Investasi' wallet type
    expect(find.text('Investasi'), findsNothing);
    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Cash/Tunai'), findsOneWidget);

    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'Cash/Tunai');
    expect(repo.wallets.first.type, 'cash');

    repo.dispose();
  });

  testWidgets('Bank and E-Wallet open attached dropdown aligned to field without modal Dialog', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(_wrapSheet(repo));
    await tester.pumpAndSettle();

    // Tap 'Bank' chip -> attached brand picker field appears
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();

    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Pilih Bank'), findsOneWidget);

    final triggerRect = tester.getRect(
      find.byKey(const ValueKey('brand_picker_bank')),
    );
    final saldoTopBefore = tester.getTopLeft(
      find.byKey(const ValueKey('keypad_field_balance')),
    ).dy;

    await tester.tap(find.text('Pilih Bank'));
    await tester.pumpAndSettle();

    // Must NOT open a modal Dialog AND must NOT push Saldo Awal downward; floats cleanly below trigger
    expect(find.byType(Dialog), findsNothing);
    final saldoTopAfter = tester.getTopLeft(
      find.byKey(const ValueKey('keypad_field_balance')),
    ).dy;
    expect(saldoTopAfter, equals(saldoTopBefore));

    final bcaItem = find.text('BCA');
    expect(bcaItem, findsOneWidget);
    final menuContainerRect = tester.getRect(
      find.byKey(const ValueKey('brand_dropdown_list_bank')),
    );
    expect(menuContainerRect.left, closeTo(triggerRect.left, 2.0));
    expect(menuContainerRect.right, closeTo(triggerRect.right, 2.0));
    expect(menuContainerRect.top, closeTo(triggerRect.bottom, 4.0));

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

  testWidgets('Bank and E-Wallet brand dropdown consistently opens inside modal bottom sheet across repeated toggles', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => WalletBloc(walletRepository: repo),
          child: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => BlocProvider.value(
                      value: context.read<WalletBloc>(),
                      child: const AddWalletBottomSheet(),
                    ),
                  );
                },
                child: const Text('Open Sheet'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    // Bank -> open -> verify BCA visible
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih Bank'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('brand_dropdown_list_bank')), findsOneWidget);
    expect(find.text('BCA'), findsOneWidget);

    // Switch to E-Wallet while open -> reset cleanly and open E-Wallet list
    await tester.tap(find.text('E-Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih E-Wallet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('brand_dropdown_list_ewallet')), findsOneWidget);
    expect(find.text('GoPay'), findsOneWidget);

    // Toggle closed then re-open -> still appears reliably
    await tester.tap(find.byKey(const ValueKey('brand_picker_trigger_ewallet')));
    await tester.pumpAndSettle();
    expect(find.text('GoPay'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('brand_picker_trigger_ewallet')));
    await tester.pumpAndSettle();
    expect(find.text('DANA'), findsOneWidget);

    // Switch back to Bank and pick Mandiri
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('brand_picker_trigger_bank')));
    await tester.pumpAndSettle();
    expect(find.text('BCA'), findsOneWidget);

    repo.dispose();
  });
}
