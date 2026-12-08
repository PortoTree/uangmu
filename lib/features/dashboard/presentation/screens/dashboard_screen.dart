import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../auth/calculator/presentation/screens/calculator_screen.dart';
import '../../../investment/presentation/screens/investment_screen.dart';
import '../../../patungan/presentation/screens/patungan_screen.dart';
import '../../../reminder/presentation/screens/reminder_screen.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../../wallet/presentation/bloc/wallet_state.dart';
import '../../../wallet/presentation/screens/wallet_management_screen.dart';
import '../../../wallet/presentation/widgets/add_wallet_bottom_sheet.dart';
import '../../../wallet/presentation/widgets/wavy_stacked_wallets_widget.dart';

class _QuickShortcutItem {
  final String keyName;
  final IconData icon;
  final Color color;
  final String label;
  final WidgetBuilder screenBuilder;

  const _QuickShortcutItem({
    required this.keyName,
    required this.icon,
    required this.color,
    required this.label,
    required this.screenBuilder,
  });
}

class _QuickMenuTile extends StatefulWidget {
  final _QuickShortcutItem item;

  const _QuickMenuTile({required this.item});

  @override
  State<_QuickMenuTile> createState() => _QuickMenuTileState();
}

class _QuickMenuTileState extends State<_QuickMenuTile> {
  final GlobalKey<TooltipState> _tooltipKey = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Material(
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
              Stack(
                clipBehavior: Clip.none,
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
                  Positioned(
                    top: -5,
                    right: -5,
                    child: Tooltip(
                      key: _tooltipKey,
                      message: 'Coming soon',
                      triggerMode: TooltipTriggerMode.manual,
                      preferBelow: false,
                      verticalOffset: 16,
                      showDuration: const Duration(seconds: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      textStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                      child: GestureDetector(
                        key: ValueKey('menu_info_${item.keyName}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _tooltipKey.currentState?.ensureTooltipVisible();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.info_rounded,
                            color: AppColors.danger,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
    );
  }
}

class DashboardScreen extends StatelessWidget {
  final SettingsRepository? settingsRepository;
  final VoidCallback? onNavigateToStats;
  final bool isBalanceHidden;
  final VoidCallback? onToggleBalanceVisibility;
  final ScrollController? scrollController;

  const DashboardScreen({
    super.key,
    this.settingsRepository,
    this.onNavigateToStats,
    this.isBalanceHidden = false,
    this.onToggleBalanceVisibility,
    this.scrollController,
  });

  static final List<_QuickShortcutItem> _quickShortcuts = [
    _QuickShortcutItem(
      keyName: 'kalkulator',
      icon: Icons.calculate_rounded,
      color: AppColors.primary,
      label: 'Kalkulator',
      screenBuilder: (_) => const CalculatorScreen(),
    ),
    _QuickShortcutItem(
      keyName: 'pengingat',
      icon: Icons.alarm_rounded,
      color: const Color(0xFFF59E0B),
      label: 'Pengingat',
      screenBuilder: (_) => const ReminderScreen(),
    ),
    _QuickShortcutItem(
      keyName: 'patungan',
      icon: Icons.groups_rounded,
      color: const Color(0xFF6366F1),
      label: 'Patungan',
      screenBuilder: (_) => const PatunganScreen(),
    ),
    _QuickShortcutItem(
      keyName: 'pasar',
      icon: Icons.trending_up_rounded,
      color: const Color(0xFF10B981),
      label: 'Pasar',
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

  void _openWalletManagement(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const WalletManagementScreen()),
    );
  }

  Widget _buildHeroTotalBalance(WalletState walletState) {
    return Column(
      key: const ValueKey('home_hero_total_balance'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Total Saldo',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  isBalanceHidden
                      ? 'Rp ••••••••'
                      : CurrencyFormatter.format(walletState.totalBalance),
                  key: const ValueKey('home_total_balance_text'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                  maxLines: 1,
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const ValueKey('home_balance_visibility_button'),
              onPressed: onToggleBalanceVisibility,
              icon: Icon(
                isBalanceHidden
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: Colors.white.withValues(alpha: 0.92),
                size: 22,
              ),
              tooltip: isBalanceHidden ? 'Tampilkan Saldo' : 'Sembunyikan Saldo',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBalanceSummaryCard({
    required Key cardKey,
    required IconData icon,
    required String title,
    required double amount,
    required String subtitle,
  }) {
    return Container(
      key: cardKey,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: Colors.white, size: 13),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              isBalanceHidden ? 'Rp ••••••••' : CurrencyFormatter.format(amount),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceBreakdownRow(WalletState walletState) {
    final primaryWallet = walletState.defaultWallet;
    final otherCount = walletState.otherWallets.length;

    return Row(
      children: [
        Expanded(
          child: _buildBalanceSummaryCard(
            cardKey: const ValueKey('primary_wallet_balance_card'),
            icon: Icons.account_balance_wallet_rounded,
            title: 'Dompet Utama',
            amount: walletState.defaultWalletBalance,
            subtitle: primaryWallet?.name ?? 'Belum ada dompet',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildBalanceSummaryCard(
            cardKey: const ValueKey('other_wallets_balance_card'),
            icon: Icons.layers_rounded,
            title: 'Saldo Lainnya',
            amount: walletState.otherWalletsBalance,
            subtitle: '$otherCount dompet lainnya',
          ),
        ),
      ],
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
                  child: _QuickMenuTile(item: item),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaPadding = MediaQuery.of(context).padding;
    final double statusBarTop = mediaPadding.top;
    final double bottomPadding = 188.0 + mediaPadding.bottom;

    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, walletState) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              // Full-width theme blue backdrop behind total balance, summary cards & upper quick menu
              Positioned(
                key: const ValueKey('home_blue_backdrop'),
                top: 0,
                left: 0,
                right: 0,
                height: statusBarTop + 264,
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

              // Foreground Home content anchored directly below status bar
              Padding(
                padding: EdgeInsets.fromLTRB(20, statusBarTop + 14, 20, bottomPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Total balance + eye toggle inside Hero section
                    _buildHeroTotalBalance(walletState),

                    const SizedBox(height: 14),

                    // Primary wallet balance (left) & other wallets total (right)
                    _buildBalanceBreakdownRow(walletState),

                    const SizedBox(height: 14),

                    // Elevated Quick Menu Section (Kalkulator, Pengingat, Patungan, Investasi)
                    _buildQuickMenuBar(context),

                    const SizedBox(height: 20),

                    // WALLETS Section (Interactive Stacked Wavy Cards)
                    WavyStackedWalletsWidget(
                      wallets: walletState.wallets,
                      isBalanceHidden: isBalanceHidden,
                      onAddWallet: () => _showAddWalletSheet(context),
                      onManageWallets: () => _openWalletManagement(context),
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
