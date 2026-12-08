import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../category/presentation/screens/category_screen.dart';
import '../../../auth/calculator/presentation/screens/calculator_screen.dart';
import '../../../reminder/presentation/screens/reminder_screen.dart';
import '../../../investment/presentation/screens/investment_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.textMuted,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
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
        title: const Text(
          'Menu',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: -0.5,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Alat & Pengelolaan Keuangan',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            _buildMenuItem(
              context: context,
              icon: Icons.category_rounded,
              iconColor: const Color(0xFF6366F1),
              title: 'Kategori',
              description: 'Kelola kategori pos pemasukan & pengeluaran',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CategoryScreen()),
                );
              },
            ),
            _buildMenuItem(
              context: context,
              icon: Icons.calculate_rounded,
              iconColor: AppColors.primary,
              title: 'Kalkulator',
              description: 'Hitung cepat transaksi & simulasi finansial',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CalculatorScreen()),
                );
              },
            ),
            _buildMenuItem(
              context: context,
              icon: Icons.alarm_rounded,
              iconColor: const Color(0xFFF59E0B),
              title: 'Pengingat',
              description: 'Jadwal, batas belanja, boros & target tabungan',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ReminderScreen()),
                );
              },
            ),
            _buildMenuItem(
              context: context,
              icon: Icons.trending_up_rounded,
              iconColor: const Color(0xFF10B981),
              title: 'Pasar',
              description: 'Pantau harga saham & kurs valuta terkini',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const InvestmentScreen()),
                );
              },
            ),
            const SizedBox(height: 100), // Space for floating bottom navigation
          ],
        ),
      ),
    );
  }
}
