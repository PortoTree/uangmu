import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/wavy_card_stack.dart';
import '../../domain/models/wallet_model.dart';
import 'wallet_card_face.dart';

class WavyStackedWalletsWidget extends StatefulWidget {
  final List<WalletModel> wallets;
  final ValueChanged<WalletModel>? onWalletSelected;
  final VoidCallback onAddWallet;
  final VoidCallback? onManageWallets;
  final bool isBalanceHidden;

  const WavyStackedWalletsWidget({
    super.key,
    required this.wallets,
    this.onWalletSelected,
    required this.onAddWallet,
    this.onManageWallets,
    this.isBalanceHidden = false,
  });

  @override
  State<WavyStackedWalletsWidget> createState() =>
      _WavyStackedWalletsWidgetState();
}

class _WavyStackedWalletsWidgetState extends State<WavyStackedWalletsWidget> {
  int _activeIndex = 0;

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
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 48,
              color: AppColors.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum Ada Dompet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: widget.onAddWallet,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text(
                'Buat Dompet Pertama',
                style: TextStyle(color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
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
              'DOMPET',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppColors.textPrimary,
              ),
            ),
            GestureDetector(
              onTap: widget.onManageWallets ?? widget.onAddWallet,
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
                  Icons.account_balance_wallet_rounded,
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
            if (widget.onWalletSelected != null &&
                index < widget.wallets.length) {
              widget.onWalletSelected!(widget.wallets[index]);
            }
          },
          itemBuilder: (context, wallet, index, isActive, diff) {
            return WalletCardFace(
              wallet: wallet,
              index: index,
              isActive: isActive,
              diff: diff,
              isBalanceHidden: widget.isBalanceHidden,
            );
          },
        ),
      ],
    );
  }
}
