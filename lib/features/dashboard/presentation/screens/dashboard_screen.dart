import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../calculator/presentation/screens/calculator_screen.dart';
import '../../../investment/presentation/screens/investment_screen.dart';
import '../../../patungan/presentation/screens/patungan_screen.dart';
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
      icon: Icons.groups_rounded,
      color: const Color(0xFF6366F1),
      label: 'Patungan',
      screenBuilder: (_) => const PatunganScreen(),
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
      key: const ValueKey('home_quick_menu_card'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.14),
            blurRadius: 24,
            spreadRadius: 1,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.10),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 8, bottom: 12),
            child: Text(
              'Menu',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Row(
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.of(context).padding.top + kToolbarHeight;

    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, walletState) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              // Full-width theme blue backdrop behind header + overlapping upper quick menu
              Positioned(
                key: const ValueKey('home_blue_backdrop'),
                top: 0,
                left: 0,
                right: 0,
                height: topInset + 82,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(18),
                    ),
                  ),
                ),
              ),

              // Foreground Home content
              Padding(
                padding: EdgeInsets.fromLTRB(20, topInset + 10, 20, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Elevated Quick Menu Section (Kalkulator, Pengingat, Patungan, Investasi)
                    _buildQuickMenuBar(context),

                    const SizedBox(height: 20),

                    // WALLETS Section (Interactive Stacked Wavy Cards)
                    WavyStackedWalletsWidget(
                      wallets: walletState.wallets,
                      isBalanceHidden: isBalanceHidden,
                      onAddWallet: () => _showAddWalletSheet(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
