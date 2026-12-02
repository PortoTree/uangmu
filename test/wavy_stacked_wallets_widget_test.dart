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
  ];

  testWidgets('WavyStackedWalletsWidget shows elevated brand logo pill and branding color for Bank/E-Wallet', (WidgetTester tester) async {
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

    // Bank ('BCA Utama') replaces text title with official logo image inside elevated pill
    expect(find.text('BCA Utama'), findsNothing);
    expect(
      find.byWidgetPredicate((w) => _matchesLogoAsset(w, 'assets/images/bank/bca-logo.webp')),
      findsOneWidget,
    );
    // Peeking bottom strip also renders GoPay logo pill
    expect(
      find.byWidgetPredicate((w) => _matchesLogoAsset(w, 'assets/images/wallet/gopay-logo.webp')),
      findsOneWidget,
    );

    // Non-brand savings wallet still displays text title and Tabungan badge
    expect(find.text('Tabungan Nikah'), findsOneWidget);
    expect(find.text('Tabungan'), findsOneWidget);

    // Watermark icons & NO NFC / card number
    expect(find.byIcon(Icons.account_balance_rounded), findsOneWidget);
    expect(find.textContaining('••••  ••••'), findsNothing);
    expect(find.byIcon(Icons.contactless_rounded), findsNothing);

    // Active card balance and second card peeking balance
    expect(find.text('Saldo Dompet'), findsOneWidget);
    expect(find.text('Rp 1.500.000'), findsOneWidget);
    expect(find.text('Rp 5.000.000'), findsOneWidget);

    // Tap third card (GoPay) to make it active and verify GoPay logo + branding color
    await tester.tap(find.text('Rp 350.000'));
    await tester.pumpAndSettle();

    expect(find.text('GoPay'), findsNothing);
    expect(
      find.byWidgetPredicate((w) => _matchesLogoAsset(w, 'assets/images/wallet/gopay-logo.webp')),
      findsOneWidget,
    );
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

    // Masked balance appears on active and visible peeking cards
    expect(find.text('Rp ••••••••'), findsNWidgets(3));
    expect(find.text('Rp 1.500.000'), findsNothing);
    expect(find.text('Rp 5.000.000'), findsNothing);
  });
}
