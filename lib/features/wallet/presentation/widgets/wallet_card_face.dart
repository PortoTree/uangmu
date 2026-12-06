import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/wavy_card_clipper.dart';
import '../../domain/models/wallet_brand.dart';
import '../../domain/models/wallet_model.dart';

class WalletCardFace extends StatelessWidget {
  final WalletModel wallet;
  final int index;
  final double diff;
  final bool isActive;
  final bool isBalanceHidden;
  final bool showActiveCardShadow;

  const WalletCardFace({
    super.key,
    required this.wallet,
    required this.index,
    this.diff = 0,
    this.isActive = true,
    this.isBalanceHidden = false,
    this.showActiveCardShadow = false,
  });

  LinearGradient _gradientFor(WalletBrand? brand) {
    if (wallet.isSavings) {
      return const LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    if (brand != null) return brand.gradient;
    return AppColors.walletGradients[index % AppColors.walletGradients.length];
  }

  IconData _iconFor(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance_rounded;
      case 'cash':
        return Icons.payments_rounded;
      case 'ewallet':
      case 'e-wallet':
        return Icons.account_balance_wallet_rounded;
      case 'savings':
      case 'tabungan':
        return Icons.savings_rounded;
      default:
        return Icons.account_balance_wallet_rounded;
    }
  }

  Widget _elevatedPill({
    required Widget child,
    bool compact = false,
    double? maxWidth,
  }) {
    return Container(
      height: compact ? 24 : 32,
      constraints: maxWidth != null ? BoxConstraints(maxWidth: maxWidth) : null,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _titlePill(WalletBrand? brand, {bool compact = false}) {
    if (wallet.isSavings || brand == null) {
      return _elevatedPill(
        compact: compact,
        maxWidth: compact ? 155 : 210,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _iconFor(wallet.type),
              color: wallet.isSavings
                  ? const Color(0xFFD97706)
                  : AppColors.primaryDark,
              size: compact ? 13 : 16,
            ),
            SizedBox(width: compact ? 5 : 6),
            Flexible(
              child: Text(
                wallet.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: compact ? 11.5 : 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label: brand.displayName,
      child: _elevatedPill(
        compact: compact,
        maxWidth: compact ? 88 : 112,
        child: Image.asset(
          brand.logoAsset,
          fit: BoxFit.contain,
          cacheWidth: 220,
        ),
      ),
    );
  }

  Widget _compactInfoRow(WalletBrand? brand) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: _titlePill(brand, compact: true),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          isBalanceHidden
              ? 'Rp ••••••••'
              : CurrencyFormatter.format(wallet.balance),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.95),
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _content(WalletBrand? brand) {
    final activeOpacity = (1 - diff.abs() * 1.8).clamp(0.0, 1.0);
    final topPeekOpacity = diff < -0.15
        ? ((-diff - 0.15) / 0.5).clamp(0.0, 1.0)
        : 0.0;
    final bottomPeekOpacity = diff > 0.15
        ? ((diff - 0.15) / 0.5).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox.expand(
      child: Stack(
        children: [
          if (activeOpacity > 0.01)
            Positioned.fill(
              child: Opacity(
                opacity: activeOpacity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _titlePill(brand),
                    if (wallet.isSavings && (wallet.targetAmount ?? 0) > 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isBalanceHidden
                                ? 'Target: Rp •••••••• • ${(wallet.savingsProgress * 100).toStringAsFixed(0)}%'
                                : 'Target: ${CurrencyFormatter.format(wallet.targetAmount!)} • ${(wallet.savingsProgress * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: wallet.savingsProgress.clamp(0.0, 1.0),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.25,
                              ),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                              minHeight: 5,
                            ),
                          ),
                        ],
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          wallet.isSavings ? 'Total Tabungan' : 'Saldo Dompet',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isBalanceHidden
                              ? 'Rp ••••••••'
                              : CurrencyFormatter.format(wallet.balance),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (topPeekOpacity > 0.01)
            Align(
              alignment: Alignment.topCenter,
              child: Opacity(
                opacity: topPeekOpacity,
                child: _compactInfoRow(brand),
              ),
            ),
          if (bottomPeekOpacity > 0.01)
            Align(
              alignment: Alignment.bottomCenter,
              child: Opacity(
                opacity: bottomPeekOpacity,
                child: _compactInfoRow(brand),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brand = WalletBrandCatalog.matchWallet(wallet);
    final card = ClipPath(
      clipper: WavyCardClipper(waveDepth: 15, isFront: isActive),
      child: Container(
        decoration: BoxDecoration(gradient: _gradientFor(brand)),
        child: Stack(
          children: [
            if (brand != null && !wallet.isSavings)
              Positioned(
                right: 10,
                bottom: 10,
                child: IgnorePointer(
                  child: Image.asset(
                    brand.logoAsset,
                    width: 118,
                    height: 46,
                    fit: BoxFit.contain,
                    cacheWidth: 260,
                    color: Colors.white.withValues(alpha: 0.14),
                    colorBlendMode: BlendMode.srcIn,
                  ),
                ),
              )
            else
              Positioned(
                right: -8,
                bottom: -12,
                child: IgnorePointer(
                  child: Icon(
                    _iconFor(wallet.type),
                    size: 88,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 17, 20, 14),
              child: _content(brand),
            ),
          ],
        ),
      ),
    );

    if (!showActiveCardShadow) return card;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6.4),
          ),
        ],
      ),
      child: card,
    );
  }
}
