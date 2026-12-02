import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/wavy_card_clipper.dart';
import '../../../../core/widgets/wavy_card_stack.dart';
import '../../domain/models/wallet_brand.dart';
import '../../domain/models/wallet_model.dart';

class WavyStackedWalletsWidget extends StatefulWidget {
  final List<WalletModel> wallets;
  final ValueChanged<WalletModel>? onWalletSelected;
  final VoidCallback onAddWallet;
  final bool isBalanceHidden;

  const WavyStackedWalletsWidget({
    super.key,
    required this.wallets,
    this.onWalletSelected,
    required this.onAddWallet,
    this.isBalanceHidden = false,
  });

  @override
  State<WavyStackedWalletsWidget> createState() => _WavyStackedWalletsWidgetState();
}

class _WavyStackedWalletsWidgetState extends State<WavyStackedWalletsWidget> {
  int _activeIndex = 0;

  LinearGradient _getGradient(WalletModel wallet, int index, WalletBrand? brand) {
    if (wallet.isSavings) {
      return const LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    if (brand != null) {
      return brand.gradient;
    }
    return AppColors.walletGradients[index % AppColors.walletGradients.length];
  }

  IconData _getWalletTypeIcon(String type) {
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

  Widget _buildElevatedPill({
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
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.95),
          width: 1.0,
        ),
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

  Widget _buildBrandLogoPill(WalletBrand brand, {bool compact = false}) {
    return Semantics(
      label: brand.displayName,
      child: _buildElevatedPill(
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

  Widget _buildLabelPill(
    WalletModel wallet, {
    required Color accentColor,
    bool compact = false,
  }) {
    return _buildElevatedPill(
      compact: compact,
      maxWidth: compact ? 155 : 210,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getWalletTypeIcon(wallet.type),
            color: accentColor,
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

  Widget _buildTitleWithBadge(
    WalletModel wallet, {
    WalletBrand? brand,
    bool compact = false,
  }) {
    if (wallet.isSavings) {
      return _buildLabelPill(
        wallet,
        accentColor: const Color(0xFFD97706),
        compact: compact,
      );
    }
    if (brand != null) {
      return _buildBrandLogoPill(brand, compact: compact);
    }
    return _buildLabelPill(
      wallet,
      accentColor: AppColors.primaryDark,
      compact: compact,
    );
  }

  Widget _buildCompactInfoRow(WalletModel wallet, WalletBrand? brand) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1.0,
            child: _buildTitleWithBadge(
              wallet,
              brand: brand,
              compact: true,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          widget.isBalanceHidden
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

  Widget _buildCardContent(WalletModel wallet, WalletBrand? brand, double diff) {
    final double activeOpacity = (1.0 - diff.abs() * 1.8).clamp(0.0, 1.0);
    final double topPeekOpacity =
        diff < -0.15 ? ((-diff - 0.15) / 0.5).clamp(0.0, 1.0) : 0.0;
    final double bottomPeekOpacity =
        diff > 0.15 ? ((diff - 0.15) / 0.5).clamp(0.0, 1.0) : 0.0;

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
                  _buildTitleWithBadge(wallet, brand: brand),
                  if (wallet.isSavings && (wallet.targetAmount ?? 0) > 0) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isBalanceHidden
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
                            backgroundColor: Colors.white.withValues(alpha: 0.25),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ],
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
                        widget.isBalanceHidden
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
              child: _buildCompactInfoRow(wallet, brand),
            ),
          ),
        if (bottomPeekOpacity > 0.01)
          Align(
            alignment: Alignment.bottomCenter,
            child: Opacity(
              opacity: bottomPeekOpacity,
              child: _buildCompactInfoRow(wallet, brand),
            ),
          ),
      ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.wallets.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(Icons.account_balance_wallet_outlined, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            const Text(
              'Belum Ada Dompet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: widget.onAddWallet,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Buat Dompet Pertama', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: WALLETS + Add button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'WALLETS',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.textPrimary,
              ),
            ),
            GestureDetector(
              onTap: widget.onAddWallet,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Animated Wavy Card Stack
        WavyCardStack<WalletModel>(
          items: widget.wallets,
          activeIndex: _activeIndex,
          cardHeight: 185.0,
          stackSpacing: 46.0,
          scaleFactor: 0.045,
          onIndexChanged: (index) {
            setState(() {
              _activeIndex = index;
            });
            if (widget.onWalletSelected != null && index < widget.wallets.length) {
              widget.onWalletSelected!(widget.wallets[index]);
            }
          },
          itemBuilder: (context, wallet, index, isActive, diff) {
            final brand = WalletBrandCatalog.matchWallet(wallet);
            return ClipPath(
              clipper: WavyCardClipper(
                waveDepth: 15,
                isFront: isActive,
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: _getGradient(wallet, index, brand),
                ),
                child: Stack(
                  children: [
                    // Watermark in bottom-right: faded white brand logo for Bank/E-Wallet,
                    // or faded icon for non-brand wallets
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
                            _getWalletTypeIcon(wallet.type),
                            size: 88,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 17, 20, 14),
                      child: _buildCardContent(wallet, brand, diff),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
