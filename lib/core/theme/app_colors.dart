import 'package:flutter/material.dart';

class AppColors {
  // Brand Sky Blue Colors
  static const Color primary = Color(0xFF0991FC); // Sky Blue (App Icon Identity)
  static const Color primaryDark = Color(0xFF0077F4);
  static const Color primaryLight = Color(0xFFE0F2FE);
  static const Color accentCyan = Color(0xFF38BDF8);

  // Backgrounds & Surfaces
  static const Color background = Color(0xFFF6F9FD); // Crisp ice-sky off-white
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF1F5F9);

  // Typography & Slates
  static const Color textPrimary = Color(0xFF0F172A); // Slate 900
  static const Color textSecondary = Color(0xFF64748B); // Slate 500
  static const Color textMuted = Color(0xFF94A3B8); // Slate 400
  static const Color border = Color(0xFFE2E8F0);

  // Status & Badges
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerLight = Color(0xFFFEE2E2);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);

  // Card Palette for Stacked Wallets
  static const List<LinearGradient> walletGradients = [
    LinearGradient(
      colors: [Color(0xFF0991FC), Color(0xFF0284C7)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFF0D9488), Color(0xFF115E59)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    LinearGradient(
      colors: [Color(0xFFD97706), Color(0xFFB45309)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  ];
}
