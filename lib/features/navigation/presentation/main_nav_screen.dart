import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:uangmu/features/analytics/presentation/screens/statistics_screen.dart';
import 'package:uangmu/features/notification/presentation/screens/notification_screen.dart';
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

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  bool _isSpeedDialOpen = false;
  late AnimationController _speedDialController;
  late Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _speedDialController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _expandAnimation = CurvedAnimation(
      parent: _speedDialController,
      curve: Curves.easeOutBack,
    );
  }

  @override
  void dispose() {
    _speedDialController.dispose();
    super.dispose();
  }

  void _toggleSpeedDial() {
    HapticFeedback.mediumImpact();
    setState(() {
      _isSpeedDialOpen = !_isSpeedDialOpen;
      if (_isSpeedDialOpen) {
        _speedDialController.forward();
      } else {
        _speedDialController.reverse();
      }
    });
  }

  void _closeSpeedDial() {
    if (_isSpeedDialOpen) {
      setState(() {
        _isSpeedDialOpen = false;
        _speedDialController.reverse();
      });
    }
  }

  void _openAddTransactionManual() {
    _closeSpeedDial();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTransactionBottomSheet(),
    );
  }

  void _openVoiceAssistant({String mode = 'voice'}) {
    _closeSpeedDial();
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

  Widget _buildSpeedDialItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required double offsetY,
  }) {
    return AnimatedBuilder(
      animation: _expandAnimation,
      builder: (context, child) {
        final progress = _expandAnimation.value;
        return Positioned(
          bottom: 100 + (offsetY * progress),
          child: Opacity(
            opacity: progress.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 0.6 + (0.4 * progress),
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                    border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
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
          _closeSpeedDial();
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

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      DashboardScreen(
        settingsRepository: widget.settingsRepository,
        onNavigateToStats: () => setState(() => _currentIndex = 1),
      ),
      const StatisticsScreen(),
      const SizedBox(), // Placeholder for Center (+)
      const NotificationScreen(),
      SettingsScreen(settingsRepository: widget.settingsRepository),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Current Page
          IndexedStack(
            index: _currentIndex,
            children: screens,
          ),

          // Speed-Dial Backdrop Overlay
          if (_isSpeedDialOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: _closeSpeedDial,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.4),
                ),
              ),
            ),

          // Floating Speed-Dial Items
          if (_isSpeedDialOpen) ...[
            _buildSpeedDialItem(
              icon: Icons.edit_note_rounded,
              label: 'Catat Manual',
              color: AppColors.primary,
              offsetY: 130,
              onTap: _openAddTransactionManual,
            ),
            _buildSpeedDialItem(
              icon: Icons.mic_rounded,
              label: 'Perintah Suara [AI ✨]',
              color: const Color(0xFF10B981),
              offsetY: 70,
              onTap: () => _openVoiceAssistant(mode: 'voice'),
            ),
            _buildSpeedDialItem(
              icon: Icons.keyboard_rounded,
              label: 'Perintah Teks [AI ✨]',
              color: const Color(0xFF8B5CF6),
              offsetY: 10,
              onTap: () => _openVoiceAssistant(mode: 'text'),
            ),
          ],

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

                  // Tab 2: Center (+) Action Button
                  Expanded(
                    child: GestureDetector(
                      onTap: _toggleSpeedDial,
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
                        child: AnimatedRotation(
                          turns: _isSpeedDialOpen ? 0.125 : 0.0,
                          duration: const Duration(milliseconds: 250),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Tab 3: Pemberitahuan
                  _buildNavItem(
                    index: 3,
                    icon: Icons.notifications_none_rounded,
                    activeIcon: Icons.notifications_rounded,
                    label: 'Notifikasi',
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
        ],
      ),
    );
  }
}
