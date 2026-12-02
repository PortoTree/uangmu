import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_brand.dart';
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

void main() {
  testWidgets('AddWalletBottomSheet shows brand dropdown for Bank instead of text input', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider(
            create: (_) => WalletBloc(walletRepository: repo),
            child: const AddWalletBottomSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default 'Tunai' shows manual text input
    expect(find.text('Nama Dompet / Akun'), findsOneWidget);
    expect(find.text('Pilih Bank'), findsNothing);

    // Tap 'Bank' chip -> manual text input disappears, 'Pilih Bank' dropdown appears
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();

    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Pilih Bank'), findsOneWidget);

    // Open Bank dropdown and select Mandiri
    await tester.tap(find.byType(DropdownButtonFormField<WalletBrand>));
    await tester.pumpAndSettle();

    expect(find.text('BCA').last, findsOneWidget);
    expect(find.text('Mandiri').last, findsOneWidget);
    await tester.tap(find.text('Mandiri').last);
    await tester.pumpAndSettle();

    // Save wallet
    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'Mandiri');
    expect(repo.wallets.first.type, 'bank');

    repo.dispose();
  });

  testWidgets('AddWalletBottomSheet shows E-Wallet dropdown and saves selected E-Wallet', (WidgetTester tester) async {
    final repo = FakeWalletRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider(
            create: (_) => WalletBloc(walletRepository: repo),
            child: const AddWalletBottomSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap 'E-Wallet' chip
    await tester.tap(find.text('E-Wallet'));
    await tester.pumpAndSettle();

    expect(find.text('Nama Dompet / Akun'), findsNothing);
    expect(find.text('Pilih E-Wallet'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<WalletBrand>));
    await tester.pumpAndSettle();

    expect(find.text('GoPay').last, findsOneWidget);
    expect(find.text('ShopeePay').last, findsOneWidget);
    await tester.tap(find.text('GoPay').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Dompet'));
    await tester.pumpAndSettle();

    expect(repo.wallets.length, 1);
    expect(repo.wallets.first.name, 'GoPay');
    expect(repo.wallets.first.type, 'ewallet');

    repo.dispose();
  });
}
