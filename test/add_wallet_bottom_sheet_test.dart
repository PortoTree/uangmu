import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/core/widgets/custom_numeric_keypad.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/wallet/domain/repositories/wallet_repository.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_event.dart';
import 'package:uangmu/features/wallet/presentation/widgets/add_wallet_bottom_sheet.dart';
import 'package:uangmu/features/wallet/presentation/widgets/edit_wallet_bottom_sheet.dart';
import 'package:uangmu/features/wallet/presentation/screens/wallet_management_screen.dart';
import 'package:uangmu/features/wallet/presentation/widgets/wallet_card_face.dart';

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
  Future<void> updateWallet({
    required String walletId,
    required String name,
    required String type,
    required double balance,
    double? targetAmount,
  }) async {
    final index = wallets.indexWhere((wallet) => wallet.id == walletId);
    if (index == -1) return;
    wallets[index] = wallets[index].copyWith(
      name: name,
      type: type,
      balance: balance,
      targetAmount: targetAmount,
    );
    _controller.add(List.unmodifiable(wallets));
  }

  @override
  Future<void> updateBalance(String walletId, double newBalance) async {}

  @override
  Future<void> setDefaultWallet(String walletId) async {
    for (var index = 0; index < wallets.length; index++) {
      wallets[index] = wallets[index].copyWith(
        isDefault: wallets[index].id == walletId,
      );
    }
    _controller.add(List.unmodifiable(wallets));
  }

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
  testWidgets('Wallet management uses the Home wallet card for every wallet', (
    WidgetTester tester,
  ) async {
    final repo = FakeWalletRepository();
    await repo.createWallet(
      name: 'Cash/Tunai',
      type: 'cash',
      initialBalance: 100000,
      isDefault: true,
    );
    await repo.createWallet(name: 'BCA', type: 'bank', initialBalance: 250000);
    final bloc = WalletBloc(walletRepository: repo)
      ..add(const LoadWalletsEvent());
    addTearDown(bloc.close);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: const WalletManagementScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WalletCardFace), findsNWidgets(2));
    expect(find.text('DOMPET'), findsNothing);
    expect(find.text('Cash/Tunai'), findsOneWidget);
    expect(find.bySemanticsLabel('BCA'), findsOneWidget);
  });

  testWidgets(
    'Add wallet preserves bank and e-wallet selections when switching types',
    (WidgetTester tester) async {
      final repo = FakeWalletRepository();
      await tester.pumpWidget(_wrapSheet(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bank'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih Bank'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BCA'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('E-Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih E-Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('GoPay'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bank'));
      await tester.pumpAndSettle();
      expect(find.text('BCA'), findsOneWidget);

      repo.dispose();
    },
  );

  testWidgets(
    'Edit bank wallet uses a brand dropdown instead of a name field',
    (WidgetTester tester) async {
      final repo = FakeWalletRepository();
      await repo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 200000,
        isDefault: true,
      );
      final bankWallet = repo.wallets.single;
      final bloc = WalletBloc(walletRepository: repo)
        ..add(const LoadWalletsEvent());
      addTearDown(bloc.close);
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => BlocProvider.value(
                      value: bloc,
                      child: EditWalletBottomSheet(wallet: bankWallet),
                    ),
                  ),
                  child: const Text('Edit bank'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit bank'));
      await tester.pumpAndSettle();

      expect(find.text('Nama Dompet'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const ValueKey('brand_picker_bank')), findsOneWidget);
      expect(find.text('BCA'), findsOneWidget);
    },
  );

  testWidgets(
    'Edit wallet preserves bank and e-wallet selections when switching types',
    (WidgetTester tester) async {
      final repo = FakeWalletRepository();
      await repo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 200000,
        isDefault: true,
      );
      final bankWallet = repo.wallets.single;
      final bloc = WalletBloc(walletRepository: repo)
        ..add(const LoadWalletsEvent());
      addTearDown(bloc.close);
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => BlocProvider.value(
                      value: bloc,
                      child: EditWalletBottomSheet(wallet: bankWallet),
                    ),
                  ),
                  child: const Text('Edit bank'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit bank'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('brand_picker_trigger_bank')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BNI').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('E-Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('brand_picker_trigger_ewallet')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GoPay').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bank'));
      await tester.pumpAndSettle();
      expect(find.text('BNI'), findsOneWidget);

      repo.dispose();
    },
  );

  testWidgets(
    'Edit cash wallet uses default name, matching keypad, and can change primary wallet',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakeWalletRepository();
      await repo.createWallet(
        name: 'Cash/Tunai',
        type: 'cash',
        initialBalance: 100000,
        isDefault: true,
      );
      await repo.createWallet(
        name: 'BCA',
        type: 'bank',
        initialBalance: 200000,
      );
      final primary = repo.wallets.first;

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) =>
                WalletBloc(walletRepository: repo)
                  ..add(const LoadWalletsEvent()),
            child: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => BlocProvider.value(
                      value: context.read<WalletBloc>(),
                      child: EditWalletBottomSheet(wallet: primary),
                    ),
                  ),
                  child: const Text('Edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.text('Cash/Tunai'), findsOneWidget);
      expect(find.text('Nama Dompet'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(
        find.byKey(const ValueKey('edit_wallet_default_switch')),
        findsOneWidget,
      );

      final handleTopBeforeKeyboard = tester
          .getTopLeft(find.byType(EditWalletBottomSheet))
          .dy;
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.byType(EditWalletBottomSheet)).dy,
        greaterThanOrEqualTo(handleTopBeforeKeyboard),
      );

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('keypad_field_balance')));
      await tester.pumpAndSettle();
      expect(find.byType(CustomNumericKeypad), findsOneWidget);

      final switchFinder = find.descendant(
        of: find.byKey(const ValueKey('edit_wallet_default_switch')),
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      expect(
        repo.wallets.firstWhere((wallet) => wallet.id == 'w_1').isDefault,
        isFalse,
      );
      expect(
        repo.wallets.firstWhere((wallet) => wallet.id == 'w_2').isDefault,
        isTrue,
      );
      repo.dispose();
    },
  );

  testWidgets('Tunai hides name input and defaults wallet name to Cash/Tunai', (
    WidgetTester tester,
  ) async {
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

  testWidgets(
    'Bank and E-Wallet open attached dropdown aligned to field without modal Dialog',
    (WidgetTester tester) async {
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
      final saldoTopBefore = tester
          .getTopLeft(find.byKey(const ValueKey('keypad_field_balance')))
          .dy;

      await tester.tap(find.text('Pilih Bank'));
      await tester.pumpAndSettle();

      // Must NOT open a modal Dialog AND must NOT push Saldo Awal downward; floats cleanly below trigger
      expect(find.byType(Dialog), findsNothing);
      final saldoTopAfter = tester
          .getTopLeft(find.byKey(const ValueKey('keypad_field_balance')))
          .dy;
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
    },
  );

  testWidgets(
    'E-Wallet opens inset Dialog brand picker without manual text field',
    (WidgetTester tester) async {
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
    },
  );

  testWidgets(
    'Tabungan uses in-app CustomNumericKeypad for Target Tabungan and closes system focus',
    (WidgetTester tester) async {
      final repo = FakeWalletRepository();

      await tester.pumpWidget(_wrapSheet(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tabungan'));
      await tester.pumpAndSettle();

      // Enter name in manual TextFormField (focuses field)
      final nameField = find.widgetWithText(
        TextFormField,
        'Nama Dompet / Akun',
      );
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
    },
  );

  testWidgets(
    'Bank and E-Wallet brand dropdown consistently opens inside modal bottom sheet across repeated toggles',
    (WidgetTester tester) async {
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
      expect(
        find.byKey(const ValueKey('brand_dropdown_list_bank')),
        findsOneWidget,
      );
      expect(find.text('BCA'), findsOneWidget);

      // Switch to E-Wallet while open -> reset cleanly and open E-Wallet list
      await tester.tap(find.text('E-Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih E-Wallet'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('brand_dropdown_list_ewallet')),
        findsOneWidget,
      );
      expect(find.text('GoPay'), findsOneWidget);

      // Toggle closed then re-open -> still appears reliably
      await tester.tap(
        find.byKey(const ValueKey('brand_picker_trigger_ewallet')),
      );
      await tester.pumpAndSettle();
      expect(find.text('GoPay'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('brand_picker_trigger_ewallet')),
      );
      await tester.pumpAndSettle();
      expect(find.text('DANA'), findsOneWidget);

      // Switch back to Bank and pick Mandiri
      await tester.tap(find.text('Bank'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('brand_picker_trigger_bank')));
      await tester.pumpAndSettle();
      expect(find.text('BCA'), findsOneWidget);

      repo.dispose();
    },
  );
}
