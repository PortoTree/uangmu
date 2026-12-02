import 'package:flutter/material.dart';
import 'wallet_model.dart';

/// Represents an official bank or e-wallet brand supported by the app.
class WalletBrand {
  final String id;
  final String displayName;
  final String logoAsset;
  final LinearGradient gradient;
  final List<String> keywords;

  const WalletBrand({
    required this.id,
    required this.displayName,
    required this.logoAsset,
    required this.gradient,
    required this.keywords,
  });
}

/// Centralized catalog of official bank and e-wallet brands, logos, and branding gradients.
class WalletBrandCatalog {
  WalletBrandCatalog._();

  static const List<WalletBrand> bankBrands = [
    WalletBrand(
      id: 'bca',
      displayName: 'BCA',
      logoAsset: 'assets/images/bank/bca-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF00529C), Color(0xFF003B73)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['bca'],
    ),
    WalletBrand(
      id: 'bni',
      displayName: 'BNI',
      logoAsset: 'assets/images/bank/bni-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF006677), Color(0xFF00444F)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['bni'],
    ),
    WalletBrand(
      id: 'bri',
      displayName: 'BRI',
      logoAsset: 'assets/images/bank/bri-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF0055A5), Color(0xFF003875)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['bri'],
    ),
    WalletBrand(
      id: 'bsi',
      displayName: 'BSI',
      logoAsset: 'assets/images/bank/bsi-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF00A39D), Color(0xFF007671)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['bsi', 'syariah indonesia'],
    ),
    WalletBrand(
      id: 'danamon',
      displayName: 'Danamon',
      logoAsset: 'assets/images/bank/danamon-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF0D5C43), Color(0xFF073B2A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['danamon'],
    ),
    WalletBrand(
      id: 'mandiri',
      displayName: 'Mandiri',
      logoAsset: 'assets/images/bank/mandiri-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF003D79), Color(0xFF002247)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['mandiri'],
    ),
    WalletBrand(
      id: 'permata',
      displayName: 'Permata Bank',
      logoAsset: 'assets/images/bank/permata-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF0062B8), Color(0xFF004182)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['permata'],
    ),
    WalletBrand(
      id: 'seabank',
      displayName: 'SeaBank',
      logoAsset: 'assets/images/bank/seabank-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFFF37021), Color(0xFFD44D08)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['seabank', 'sea bank'],
    ),
  ];

  static const List<WalletBrand> ewalletBrands = [
    WalletBrand(
      id: 'blu_bca',
      displayName: 'Blu BCA',
      logoAsset: 'assets/images/wallet/blu_bca-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF00A8E8), Color(0xFF0077B6)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['blu', 'bca digital', 'bcadigital', 'blu_bca'],
    ),
    WalletBrand(
      id: 'dana',
      displayName: 'DANA',
      logoAsset: 'assets/images/wallet/dana-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF118EEA), Color(0xFF0B6CB8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['dana'],
    ),
    WalletBrand(
      id: 'gopay',
      displayName: 'GoPay',
      logoAsset: 'assets/images/wallet/gopay-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFF00AED6), Color(0xFF007F9E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['gopay', 'go-pay'],
    ),
    WalletBrand(
      id: 'shopeepay',
      displayName: 'ShopeePay',
      logoAsset: 'assets/images/wallet/shopeepay-logo.webp',
      gradient: LinearGradient(
        colors: [Color(0xFFEE4D2D), Color(0xFFC62E14)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      keywords: ['shopeepay', 'shopee pay'],
    ),
  ];

  static List<WalletBrand> forType(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return bankBrands;
      case 'ewallet':
      case 'e-wallet':
        return ewalletBrands;
      default:
        return const [];
    }
  }

  /// Matches a [WalletModel] to a brand based on wallet type and name.
  /// Checks e-wallet brands first (so 'Blu BCA' matches before 'BCA'),
  /// using whole-word boundaries for legacy wallet names.
  static WalletBrand? matchWallet(WalletModel wallet) {
    final normalizedType = wallet.type.toLowerCase();
    final normalizedName = wallet.name.trim().toLowerCase();
    if (normalizedName.isEmpty) return null;

    if (normalizedType == 'ewallet' || normalizedType == 'e-wallet') {
      return _findMatch(ewalletBrands, normalizedName);
    }
    if (normalizedType == 'bank' || normalizedType == 'other') {
      // Check e-wallets first so 'Blu BCA' saved under 'bank' still resolves cleanly.
      return _findMatch([...ewalletBrands, ...bankBrands], normalizedName);
    }
    return null;
  }

  static WalletBrand? _findMatch(List<WalletBrand> candidates, String normalizedName) {
    for (final brand in candidates) {
      if (normalizedName == brand.displayName.toLowerCase() ||
          normalizedName == brand.id) {
        return brand;
      }
    }
    for (final brand in candidates) {
      for (final kw in brand.keywords) {
        final pattern = RegExp('(^|\\s|-|_)${RegExp.escape(kw)}(\$|\\s|-|_)');
        if (pattern.hasMatch(normalizedName)) {
          return brand;
        }
      }
    }
    return null;
  }
}
