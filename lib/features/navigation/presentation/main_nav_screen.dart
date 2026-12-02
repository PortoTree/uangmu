import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/account/presentation/screens/account_screen.dart';
import 'package:uangmu/features/analytics/presentation/screens/statistics_screen.dart';
import 'package:uangmu/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:uangmu/features/notification/presentation/screens/notification_screen.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/transaction/presentation/widgets/add_transaction_bottom_sheet.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_state.dart';

class MainNavigationScreen extends StatefulWidget {
  final SettingsRepository settingsRepository;

  const MainNavigationScreen({
    super.key,
    required this.settingsRepository,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final ScrollController _dashboardScrollController = ScrollController();
  final ValueNotifier<double> _homeHeaderProgress = ValueNotifier<double>(0.0);
  int _currentIndex = 0;
  bool _isBalanceHidden = false;
  Offset? _assistantOffset;

  @override
  void initState() {
    super.initState();
    _loadBalanceVisibility();
    _dashboardScrollController.addListener(_onDashboardScroll);
  }

  @override
  void dispose() {
    _dashboardScrollController.removeListener(_onDashboardScroll);
    _dashboardScrollController.dispose();
    _homeHeaderProgress.dispose();
    super.dispose();
  }

  void _onDashboardScroll() {
    if (!_dashboardScrollController.hasClients) return;
    final next = (_dashboardScrollController.offset / 220.0).clamp(0.0, 1.0);
    if ((next - _homeHeaderProgress.value).abs() >= 0.05 ||
        next == 0.0 ||
        next == 1.0) {
      _homeHeaderProgress.value = next;
    }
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
    HapticFeedback.lightImpact();
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isBalanceHidden = !_isBalanceHidden;
    });
    await prefs.setBool('is_balance_hidden', _isBalanceHidden);
  }

  void _navigateToHome() {
    HapticFeedback.lightImpact();
    if (_currentIndex != 0) {
      setState(() => _currentIndex = 0);
    }
    if (_dashboardScrollController.hasClients && _dashboardScrollController.offset > 0) {
      _dashboardScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openAddTransactionManual() {
    HapticFeedback.mediumImpact();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTransactionBottomSheet(),
    );
  }

  void _openVoiceAssistant({String mode = 'voice'}) {
    HapticFeedback.lightImpact();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => VoiceAssistantBottomSheet(
        settingsRepository: widget.settingsRepository,
        initialMode: mode,
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _currentIndex = index);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              size: 24,
              color: isSelected ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountNavItem() {
    final isSelected = _currentIndex == 4;
    return Expanded(
      child: GestureDetector(
        key: const ValueKey('nav_account_tab'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _currentIndex = 4);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : AppColors.surfaceVariant,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  width: isSelected ? 2.0 : 1.5,
                ),
              ),
              child: Icon(
                Icons.person_rounded,
                size: 15,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Akun',
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingAssistant(BoxConstraints constraints) {
    const double buttonSize = 64.0;
    final mediaPadding = MediaQuery.of(context).padding;

    final double minX = 12.0;
    final double maxX = math.max(minX, constraints.maxWidth - buttonSize - 16.0);
    final double minY = mediaPadding.top + 12.0;
    final double maxY = math.max(
      minY,
      constraints.maxHeight - mediaPadding.bottom - 96.0 - buttonSize,
    );

    final Offset currentOffset = _assistantOffset == null
        ? Offset(maxX, maxY)
        : Offset(
            _assistantOffset!.dx.clamp(minX, maxX),
            _assistantOffset!.dy.clamp(minY, maxY),
          );

    return Positioned(
      left: currentOffset.dx,
      top: currentOffset.dy,
      child: GestureDetector(
        key: const ValueKey('floating_ai_assistant_button'),
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) {
          setState(() {
            final base = _assistantOffset ?? currentOffset;
            _assistantOffset = Offset(
              (base.dx + details.delta.dx).clamp(minX, maxX),
              (base.dy + details.delta.dy).clamp(minY, maxY),
            );
          });
        },
        onTap: () => _openVoiceAssistant(mode: 'voice'),
        child: SizedBox(
          width: buttonSize,
          height: buttonSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                right: 3,
                bottom: 3,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
              ),
              Image.asset(
                'assets/images/asisten.webp',
                width: buttonSize,
                height: buttonSize,
                fit: BoxFit.contain,
                cacheWidth: 180,
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildPersistentHeader(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bool isHome = _currentIndex == 0;

    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: ValueListenableBuilder<double>(
        valueListenable: _homeHeaderProgress,
        builder: (context, progress, _) {
          final bool useLightStatusBar = isHome && progress < 0.85;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: useLightStatusBar
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: Container(
              key: const ValueKey('persistent_header_container'),
              padding: EdgeInsets.only(top: topPadding),
              decoration: BoxDecoration(
                color: isHome ? Colors.transparent : AppColors.background,
              ),
              child: SizedBox(
                height: kToolbarHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      GestureDetector(
                        key: const ValueKey('header_home_logo_button'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _navigateToHome,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: isHome ? 0.65 : 0.0),
                              width: isHome ? 1.5 : 0.0,
                            ),
                            boxShadow: isHome
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.14),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              'assets/images/app_icon.png',
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      if (!isHome) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: BlocBuilder<WalletBloc, WalletState>(
                            builder: (context, walletState) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        _isBalanceHidden
                                            ? 'Rp ••••••••'
                                            : CurrencyFormatter.format(walletState.totalBalance),
                                        key: const ValueKey('header_total_balance_text'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                          letterSpacing: -0.5,
                                          color: AppColors.textPrimary,
                                        ),
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    key: const ValueKey('header_balance_visibility_button'),
                                    onPressed: _toggleBalanceVisibility,
                                    icon: Icon(
                                      _isBalanceHidden
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      color: AppColors.textSecondary,
                                      size: 22,
                                    ),
                                    tooltip: _isBalanceHidden
                                        ? 'Tampilkan Saldo'
                                        : 'Sembunyikan Saldo',
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      DashboardScreen(
        settingsRepository: widget.settingsRepository,
        onNavigateToStats: () => setState(() => _currentIndex = 1),
        isBalanceHidden: _isBalanceHidden,
        onToggleBalanceVisibility: _toggleBalanceVisibility,
        scrollController: _dashboardScrollController,
      ),
      const StatisticsScreen(showAppBar: false),
      const SizedBox(), // Placeholder for Center (+)
      const NotificationScreen(showAppBar: false),
      AccountScreen(
        settingsRepository: widget.settingsRepository,
        showAppBar: false,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: _currentIndex == 0,
      appBar: _buildPersistentHeader(context),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Current Page
              IndexedStack(
                index: _currentIndex,
                children: screens,
              ),

              // Floating Curved Bottom Navigation Dock
              SafeArea(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(34),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Tab 0: Home
                      _buildNavItem(
                        index: 0,
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        label: 'Home',
                      ),
                      // Tab 1: Statistik
                      _buildNavItem(
                        index: 1,
                        icon: Icons.donut_large_outlined,
                        activeIcon: Icons.donut_large_rounded,
                        label: 'Statistik',
                      ),

                      // Tab 2: Center (+) Action Button -> Direct Manual Entry
                      Expanded(
                        child: GestureDetector(
                          key: const ValueKey('nav_add_manual_button'),
                          onTap: _openAddTransactionManual,
                          child: Container(
                            height: 52,
                            width: 52,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.primary, AppColors.primaryDark],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                      ),

                      // Tab 3: Notifikasi
                      _buildNavItem(
                        index: 3,
                        icon: Icons.notifications_outlined,
                        activeIcon: Icons.notifications_rounded,
                        label: 'Notifikasi',
                      ),
                      // Tab 4: Akun
                      _buildAccountNavItem(),
                    ],
                  ),
                ),
              ),

              // Draggable Floating AI Assistant Button
              _buildFloatingAssistant(constraints),
            ],
          );
        },
      ),
    );
  }
}
