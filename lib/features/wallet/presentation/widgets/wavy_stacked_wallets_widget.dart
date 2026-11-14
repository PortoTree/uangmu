import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/wavy_card_clipper.dart';
import '../../domain/models/wallet_model.dart';

class WavyStackedWalletsWidget extends StatefulWidget {
  final List<WalletModel> wallets;
  final ValueChanged<WalletModel>? onWalletSelected;
  final VoidCallback onAddWallet;

  const WavyStackedWalletsWidget({
    super.key,
    required this.wallets,
    this.onWalletSelected,
    required this.onAddWallet,
  });

  @override
  State<WavyStackedWalletsWidget> createState() => _WavyStackedWalletsWidgetState();
}

class _WavyStackedWalletsWidgetState extends State<WavyStackedWalletsWidget> {
  int _activeIndex = 0;

  @override
  void didUpdateWidget(covariant WavyStackedWalletsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIndex >= widget.wallets.length && widget.wallets.isNotEmpty) {
      _activeIndex = widget.wallets.length - 1;
    }
  }

  LinearGradient _getGradient(int index) {
    return AppColors.walletGradients[index % AppColors.walletGradients.length];
  }

  String _formatMaskedNumber(WalletModel wallet) {
    // Generate a consistent 4-digit representation from id or name
    final hash = wallet.id.replaceAll(RegExp(r'[^0-9]'), '');
    final lastFour = hash.length >= 4 ? hash.substring(hash.length - 4) : '1018';
    return '••••  ••••  $lastFour';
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

    // Reorder wallets so non-active are on top, active is at the bottom (front)
    final orderedIndices = <int>[];
    for (int i = 0; i < widget.wallets.length; i++) {
      if (i != _activeIndex) {
        orderedIndices.add(i);
      }
    }
    orderedIndices.add(_activeIndex); // active comes last so it renders on top/front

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
        const SizedBox(height: 14),

        // Stack of Wavy Cards
        LayoutBuilder(
          builder: (context, constraints) {
            const double tabHeight = 52.0;
            const double expandedHeight = 175.0;
            final int otherCardsCount = widget.wallets.length - 1;
            final double totalHeight = (otherCardsCount * tabHeight) + expandedHeight;

            return SizedBox(
              height: totalHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: orderedIndices.asMap().entries.map((entry) {
                  final stackPos = entry.key; // 0, 1, 2...
                  final actualIdx = entry.value;
                  final wallet = widget.wallets[actualIdx];
                  final isExpanded = actualIdx == _activeIndex;
                  final topOffset = stackPos * tabHeight;

                  return Positioned(
                    top: topOffset,
                    left: 0,
                    right: 0,
                    height: isExpanded ? expandedHeight : 90.0,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _activeIndex = actualIdx;
                        });
                        if (widget.onWalletSelected != null) {
                          widget.onWalletSelected!(wallet);
                        }
                      },
                      child: ClipPath(
                        clipper: WavyCardClipper(
                          waveDepth: 18,
                          isFront: isExpanded,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: _getGradient(actualIdx),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Top Row of Card
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        wallet.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatMaskedNumber(wallet),
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.8),
                                          fontSize: 13,
                                          letterSpacing: 1.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  // Contactless waves icon
                                  const Icon(
                                    Icons.contactless_rounded,
                                    color: Colors.white70,
                                    size: 24,
                                  ),
                                ],
                              ),

                              // Bottom Row (Shown fully on active card)
                              if (isExpanded) ...[
                                const Spacer(),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Saldo Dompet',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.75),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          CurrencyFormatter.format(wallet.balance),
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                            letterSpacing: -0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Two overlapping circles (MasterCard style)
                                    SizedBox(
                                      width: 44,
                                      height: 28,
                                      child: Stack(
                                        children: [
                                          Positioned(
                                            left: 0,
                                            child: Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white.withValues(alpha: 0.5),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: 14,
                                            child: Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Colors.white.withValues(alpha: 0.35),
                                              ),
                                            ),
                                          ),
                                        ],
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
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }
}
