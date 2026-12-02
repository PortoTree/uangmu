import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';
import 'package:uangmu/features/wallet/presentation/widgets/wavy_stacked_wallets_widget.dart';

bool _matchesLogoAsset(Widget w, String expectedAsset) {
  if (w is! Image) return false;
  final provider = w.image;
  if (provider is AssetImage) return provider.assetName == expectedAsset;
  if (provider is ResizeImage) {
    final inner = provider.imageProvider;
    return inner is AssetImage && inner.assetName == expectedAsset;
  }
  return false;
}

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
    WalletModel(
      id: 'w3',
      name: 'GoPay',
      type: 'ewallet',
      balance: 350000,
      isDefault: false,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
    WalletModel(
      id: 'w4',
      name: 'Cash/Tunai',
      type: 'cash',
      balance: 200000,
      isDefault: false,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
  ];

  testWidgets('WavyStackedWalletsWidget shows logo pill + logo watermark for brands and wallet-name pill for savings/cash', (WidgetTester tester) async {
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

    // Bank ('BCA Utama'): elevated logo pill + bottom-right watermark logo (2 Image widgets)
    expect(find.text('BCA Utama'), findsNothing);
    expect(
      find.byWidgetPredicate((w) => _matchesLogoAsset(w, 'assets/images/bank/bca-logo.webp')),
      findsNWidgets(2),
    );

    // E-wallet ('GoPay') peeking below: logo pill + watermark logo (2 Image widgets)
    expect(
      find.byWidgetPredicate((w) => _matchesLogoAsset(w, 'assets/images/wallet/gopay-logo.webp')),
      findsNWidgets(2),
    );

    // Tabungan shows wallet name directly in pill (NO duplicate "Tabungan" label)
    expect(find.text('Tabungan Nikah'), findsOneWidget);
    expect(find.text('Tabungan'), findsNothing);

    // Non-brand savings uses Material watermark icon
    expect(find.byIcon(Icons.savings_rounded), findsNWidgets(2));

    // Verify NO NFC or masked card number
    expect(find.textContaining('••••  ••••'), findsNothing);
    expect(find.byIcon(Icons.contactless_rounded), findsNothing);

    // Active card balance and second card peeking balance
    expect(find.text('Saldo Dompet'), findsOneWidget);
    expect(find.text('Rp 1.500.000'), findsOneWidget);
    expect(find.text('Rp 5.000.000'), findsOneWidget);
  });

  testWidgets('WavyStackedWalletsWidget displays Cash/Tunai pill when cash card is visible', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WavyStackedWalletsWidget(
            wallets: [testWallets[3]],
            onAddWallet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cash/Tunai'), findsOneWidget);
    expect(find.byIcon(Icons.payments_rounded), findsNWidgets(2)); // Pill icon + watermark
    expect(find.text('Rp 200.000'), findsOneWidget);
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
            wallets: testWallets.take(3).toList(),
            isBalanceHidden: true,
            onAddWallet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Masked balance appears on active and visible peeking cards
    expect(find.text('Rp ••••••••'), findsNWidgets(3));
    expect(find.text('Rp 1.500.000'), findsNothing);
    expect(find.text('Rp 5.000.000'), findsNothing);
  });
}
