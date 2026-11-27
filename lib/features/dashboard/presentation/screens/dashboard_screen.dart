import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../../wallet/presentation/bloc/wallet_state.dart';
import '../../../wallet/presentation/widgets/add_wallet_bottom_sheet.dart';
import '../../../wallet/presentation/widgets/wavy_stacked_wallets_widget.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import '../../../category/presentation/screens/category_screen.dart';
import '../../../calculator/presentation/screens/calculator_screen.dart';
import '../../../reminder/presentation/screens/reminder_screen.dart';
import '../../../investment/presentation/screens/investment_screen.dart';

class DashboardScreen extends StatefulWidget {
  final SettingsRepository? settingsRepository;
  final VoidCallback? onNavigateToStats;

  const DashboardScreen({
    super.key,
    this.settingsRepository,
    this.onNavigateToStats,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isBalanceHidden = false;

  @override
  void initState() {
    super.initState();
    _loadBalanceVisibility();
  }

  Future<void> _loadBalanceVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isBalanceHidden = prefs.getBool('is_balance_hidden') ?? false;
      });
    }
  }

  Future<void> _toggleBalanceVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isBalanceHidden = !_isBalanceHidden;
    });
    await prefs.setBool('is_balance_hidden', _isBalanceHidden);
  }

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

  void _showVoiceAssistantSheet(BuildContext context) {
    final repo = widget.settingsRepository ?? context.read<SettingsRepository>();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => VoiceAssistantBottomSheet(settingsRepository: repo),
    );
  }

  Widget _buildQuickActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: Row(
          children: [
            GestureDetector(
              onTap: () => _showVoiceAssistantSheet(context),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              '+UangMu',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                letterSpacing: -0.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
      body: BlocBuilder<WalletBloc, WalletState>(
        builder: (context, walletState) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Total Saldo Section
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ],
                    border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Saldo Keseluruhan',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.successLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  '${walletState.wallets.length} Dompet',
                                  style: const TextStyle(
                                    color: AppColors.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _isBalanceHidden
                                  ? 'Rp ••••••••'
                                  : CurrencyFormatter.format(walletState.totalBalance),
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            onPressed: _toggleBalanceVisibility,
                            icon: Icon(
                              _isBalanceHidden
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: AppColors.textSecondary,
                              size: 24,
                            ),
                            tooltip: _isBalanceHidden ? 'Tampilkan Saldo' : 'Sembunyikan Saldo',
                            splashRadius: 20,
                          ),
                        ],
                      ),
                      if (walletState.defaultWallet != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Dompet Utama: ${walletState.defaultWallet!.name}',
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 4 Circular Quick Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildQuickActionButton(
                      context: context,
                      icon: Icons.category_rounded,
                      label: 'Kategori',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CategoryScreen()),
                        );
                      },
                    ),
                    _buildQuickActionButton(
                      context: context,
                      icon: Icons.calculate_rounded,
                      label: 'Kalkulator',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CalculatorScreen()),
                        );
                      },
                    ),
                    _buildQuickActionButton(
                      context: context,
                      icon: Icons.alarm_rounded,
                      label: 'Pengingat',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ReminderScreen()),
                        );
                      },
                    ),
                    _buildQuickActionButton(
                      context: context,
                      icon: Icons.trending_up_rounded,
                      label: 'Investasi',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const InvestmentScreen()),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // WALLETS Section (Interactive Stacked Wavy Cards)
                WavyStackedWalletsWidget(
                  wallets: walletState.wallets,
                  isBalanceHidden: _isBalanceHidden,
                  onAddWallet: () => _showAddWalletSheet(context),
                ),

                const SizedBox(height: 100), // Space for bottom navigation dock
              ],
            ),
          );
        },
      ),
    );
  }
}
