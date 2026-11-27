import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/wavy_card_clipper.dart';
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
  int? _activeIndex = 0;

  @override
  void didUpdateWidget(covariant WavyStackedWalletsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIndex != null &&
        _activeIndex! >= widget.wallets.length &&
        widget.wallets.isNotEmpty) {
      _activeIndex = widget.wallets.length - 1;
    }
  }

  LinearGradient _getGradient(WalletModel wallet, int index) {
    if (wallet.isSavings) {
      return const LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    return AppColors.walletGradients[index % AppColors.walletGradients.length];
  }

  void _onCardTap(int index) {
    setState(() {
      if (_activeIndex == index) {
        _activeIndex = null;
      } else {
        _activeIndex = index;
      }
    });
    if (widget.onWalletSelected != null && _activeIndex != null) {
      widget.onWalletSelected!(widget.wallets[_activeIndex!]);
    }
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

    const double tabHeight = 56.0;
    const double expandedHeight = 190.0;
    final int count = widget.wallets.length;

    final double totalHeight = _activeIndex != null
        ? ((count - 1) * tabHeight) + expandedHeight
        : ((count - 1) * tabHeight) + 120.0;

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
        const SizedBox(height: 16),

        // Apple Wallet Peek & Pop Animated Stack
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: List.generate(count, (index) {
              final wallet = widget.wallets[index];
              final isExpanded = _activeIndex == index;

              // Calculate top position based on Apple Wallet peek & pop logic
              double topOffset;
              if (_activeIndex == null) {
                topOffset = index * tabHeight;
              } else if (index <= _activeIndex!) {
                topOffset = index * tabHeight;
              } else {
                topOffset = (_activeIndex! * tabHeight) +
                    expandedHeight +
                    ((index - _activeIndex! - 1) * tabHeight);
              }

              return AnimatedPositioned(
                key: ValueKey(wallet.id),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                top: topOffset,
                left: 0,
                right: 0,
                height: expandedHeight,
                child: GestureDetector(
                  onTap: () => _onCardTap(index),
                  child: ClipPath(
                    clipper: WavyCardClipper(
                      waveDepth: 18,
                      isFront: isExpanded,
                    ),
                    child: Container(
                      height: expandedHeight,
                      decoration: BoxDecoration(
                        gradient: _getGradient(wallet, index),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: expandedHeight - 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Top Row: Title + (optional tab balance if collapsed)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      if (wallet.isSavings) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          margin: const EdgeInsets.only(right: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.25),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.savings_rounded, color: Colors.white, size: 12),
                                              SizedBox(width: 4),
                                              Text(
                                                'Tabungan',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      Text(
                                        wallet.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  // When not expanded, show balance subtly on the right of the tab
                                  if (!isExpanded)
                                    Text(
                                      widget.isBalanceHidden
                                          ? 'Rp ••••••••'
                                          : CurrencyFormatter.format(wallet.balance),
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),

                              // If expanded, show target progress (if savings) and full balance
                              if (isExpanded) ...[
                                const SizedBox(height: 12),
                                if (wallet.isSavings && (wallet.targetAmount ?? 0) > 0) ...[
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            widget.isBalanceHidden
                                                ? 'Target: Rp ••••••••'
                                                : 'Target: ${CurrencyFormatter.format(wallet.targetAmount!)}',
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.9),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            '${(wallet.savingsProgress * 100).toStringAsFixed(0)}%',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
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
                                      const SizedBox(height: 8),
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
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}
