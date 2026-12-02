import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_brand.dart';
import 'package:uangmu/features/wallet/domain/models/wallet_model.dart';

void main() {
  group('WalletBrandCatalog', () {
    test('returns 8 banks for bank type and 4 ewallets for ewallet type', () {
      final banks = WalletBrandCatalog.forType('bank');
      final ewallets = WalletBrandCatalog.forType('ewallet');
      final cash = WalletBrandCatalog.forType('cash');

      expect(banks.length, 8);
      expect(
        banks.map((b) => b.displayName),
        containsAll([
          'BCA',
          'BNI',
          'BRI',
          'BSI',
          'Danamon',
          'Mandiri',
          'Permata Bank',
          'SeaBank',
        ]),
      );

      expect(ewallets.length, 4);
      expect(
        ewallets.map((b) => b.displayName),
        containsAll([
          'Blu BCA',
          'DANA',
          'GoPay',
          'ShopeePay',
        ]),
      );

      expect(cash, isEmpty);
    });

    test('matches exact and legacy wallet names to the right brand without BCA/Blu collision', () {
      final now = DateTime.now();

      final bluWallet = WalletModel(
        id: '1',
        name: 'Blu BCA',
        type: 'ewallet',
        createdAt: now,
        updatedAt: now,
      );
      final bluLegacyBankWallet = WalletModel(
        id: '1b',
        name: 'Blu BCA',
        type: 'bank',
        createdAt: now,
        updatedAt: now,
      );
      final bcaLegacyWallet = WalletModel(
        id: '2',
        name: 'BCA Utama',
        type: 'bank',
        createdAt: now,
        updatedAt: now,
      );
      final cashWallet = WalletModel(
        id: '3',
        name: 'Dompet Saku',
        type: 'cash',
        createdAt: now,
        updatedAt: now,
      );
      final unrelatedBriSubstring = WalletModel(
        id: '4',
        name: 'Pribadi',
        type: 'bank',
        createdAt: now,
        updatedAt: now,
      );

      final matchedBlu = WalletBrandCatalog.matchWallet(bluWallet);
      final matchedBluBank = WalletBrandCatalog.matchWallet(bluLegacyBankWallet);
      final matchedBca = WalletBrandCatalog.matchWallet(bcaLegacyWallet);
      final matchedCash = WalletBrandCatalog.matchWallet(cashWallet);
      final matchedUnrelated = WalletBrandCatalog.matchWallet(unrelatedBriSubstring);

      expect(matchedBlu?.id, 'blu_bca');
      expect(matchedBlu?.logoAsset, 'assets/images/wallet/blu_bca-logo.webp');
      expect(matchedBluBank?.id, 'blu_bca');

      expect(matchedBca?.id, 'bca');
      expect(matchedBca?.logoAsset, 'assets/images/bank/bca-logo.webp');

      expect(matchedCash, isNull);
      expect(matchedUnrelated, isNull);
    });
  });
}
