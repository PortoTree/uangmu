import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/wallet/presentation/widgets/wavy_stacked_wallets_widget.dart';

void main() {
  final testWallets = [
    WalletModel(
      id: 'w1',
      name: 'BCA Utama',
      type: 'bank',
      balance: 1500000,
      isDefault: true,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
    WalletModel(
      id: 'w2',
      name: 'Tabungan Nikah',
      type: 'savings',
      balance: 5000000,
      targetAmount: 20000000,
      isDefault: false,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
  ];

  testWidgets('WavyStackedWalletsWidget renders wallets without card number, NFC, or MasterCard', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyStackedWalletsWidget(
            wallets: testWallets,
            onAddWallet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify wallet names exist
    expect(find.text('BCA Utama'), findsOneWidget);
    expect(find.text('Tabungan Nikah'), findsOneWidget);

    // Verify Tabungan badge exists
    expect(find.text('Tabungan'), findsOneWidget);

    // Verify watermark icons are rendered
    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget);
    expect(find.byIcon(Icons.savings_rounded), findsNWidgets(2)); // Badge + watermark

    // Verify NO card number / masked digits (like "•••• ••••")
    expect(find.textContaining('••••  ••••'), findsNothing);

    // Verify NO NFC or MasterCard
    expect(find.byIcon(Icons.contactless_rounded), findsNothing);

    // Initial state: first card is active, shows large balance
    expect(find.text('Saldo Dompet'), findsOneWidget);
    expect(find.text('Rp 1.500.000'), findsOneWidget);

    // Second card (inactive) shows tab balance
    expect(find.text('Rp 5.000.000'), findsOneWidget);
  });

  testWidgets('WavyStackedWalletsWidget taps second card and pops it active with progress', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyStackedWalletsWidget(
            wallets: testWallets,
            onAddWallet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap on second card
    await tester.tap(find.text('Tabungan Nikah'));
    await tester.pumpAndSettle();

    // Now second card is active
    expect(find.text('Total Tabungan'), findsOneWidget);
    expect(find.text('Target: Rp 20.000.000 • 25%'), findsOneWidget);
  });

  testWidgets('WavyStackedWalletsWidget masks balances when isBalanceHidden is true', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyStackedWalletsWidget(
            wallets: testWallets,
            isBalanceHidden: true,
            onAddWallet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Masked balance appears on active and tab
    expect(find.text('Rp ••••••••'), findsNWidgets(2));
    expect(find.text('Rp 1.500.000'), findsNothing);
    expect(find.text('Rp 5.000.000'), findsNothing);
  });
}
