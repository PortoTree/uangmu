import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../calculator/presentation/screens/calculator_screen.dart';
import '../../../category/presentation/screens/category_screen.dart';
import '../../../investment/presentation/screens/investment_screen.dart';
import '../../../reminder/presentation/screens/reminder_screen.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../../wallet/presentation/bloc/wallet_state.dart';
import '../../../wallet/presentation/widgets/add_wallet_bottom_sheet.dart';
import '../../../wallet/presentation/widgets/wavy_stacked_wallets_widget.dart';

class _QuickShortcutItem {
  final IconData icon;
  final Color color;
  final String label;
  final WidgetBuilder screenBuilder;

  const _QuickShortcutItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.screenBuilder,
  });
}

class DashboardScreen extends StatelessWidget {
  final SettingsRepository? settingsRepository;
  final VoidCallback? onNavigateToStats;
  final bool isBalanceHidden;
  final ScrollController? scrollController;

  const DashboardScreen({
    super.key,
    this.settingsRepository,
    this.onNavigateToStats,
    this.isBalanceHidden = false,
    this.scrollController,
  });

  static final List<_QuickShortcutItem> _quickShortcuts = [
    _QuickShortcutItem(
      icon: Icons.calculate_rounded,
      color: AppColors.primary,
      label: 'Kalkulator',
      screenBuilder: (_) => const CalculatorScreen(),
    ),
    _QuickShortcutItem(
      icon: Icons.alarm_rounded,
      color: const Color(0xFFF59E0B),
      label: 'Pengingat',
      screenBuilder: (_) => const ReminderScreen(),
    ),
    _QuickShortcutItem(
      icon: Icons.category_rounded,
      color: const Color(0xFF6366F1),
      label: 'Kategori',
      screenBuilder: (_) => const CategoryScreen(),
    ),
    _QuickShortcutItem(
      icon: Icons.trending_up_rounded,
      color: const Color(0xFF10B981),
      label: 'Investasi',
      screenBuilder: (_) => const InvestmentScreen(),
    ),
  ];

  void _showAddWalletSheet(BuildContext context) {
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const AddWalletBottomSheet(),
    );
  }

  Widget _buildQuickMenuBar(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final item in _quickShortcuts)
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: item.screenBuilder),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            item.icon,
                            color: item.color,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.label,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, walletState) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quick Menu Section (Kalkulator, Pengingat, Kategori, Investasi)
              _buildQuickMenuBar(context),

              const SizedBox(height: 18),

              // WALLETS Section (Interactive Stacked Wavy Cards)
              WavyStackedWalletsWidget(
                wallets: walletState.wallets,
                isBalanceHidden: isBalanceHidden,
                onAddWallet: () => _showAddWalletSheet(context),
              ),

              const SizedBox(height: 100), // Space for bottom navigation dock
            ],
          ),
        );
      },
    );
  }
}
