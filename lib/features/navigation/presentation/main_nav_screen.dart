import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:uangmu/features/analytics/presentation/screens/statistics_screen.dart';
import 'package:uangmu/features/menu/presentation/screens/menu_screen.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/settings/presentation/screens/settings_screen.dart';
import 'package:uangmu/features/transaction/presentation/widgets/add_transaction_bottom_sheet.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';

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
  int _currentIndex = 0;
  Offset? _assistantOffset;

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
              // Subtle shadow halo under the round character badge without clipping the bubble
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

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      DashboardScreen(
        settingsRepository: widget.settingsRepository,
        onNavigateToStats: () => setState(() => _currentIndex = 1),
      ),
      const StatisticsScreen(),
      const SizedBox(), // Placeholder for Center (+)
      const MenuScreen(),
      SettingsScreen(settingsRepository: widget.settingsRepository),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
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

                      // Tab 3: Menu
                      _buildNavItem(
                        index: 3,
                        icon: Icons.grid_view_outlined,
                        activeIcon: Icons.grid_view_rounded,
                        label: 'Menu',
                      ),
                      // Tab 4: Pengaturan
                      _buildNavItem(
                        index: 4,
                        icon: Icons.settings_outlined,
                        activeIcon: Icons.settings_rounded,
                        label: 'Pengaturan',
                      ),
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
