import 'package:flutter/material.dart';

/// Couleurs de l'app, en mode clair ou sombre (voir AppAppearance). Les couleurs qui changent avec le mode sont des
/// getters : elles ne peuvent pas être utilisées dans une expression `const`.
class AppColors {
  /// Mode sombre en cours (réglé par AppAppearance avant chaque reconstruction de l'app).
  static bool isDark = false;

  static Color _m(int light, int dark) => Color(isDark ? dark : light);

  // Primary Brand Colors (Lime / Padel Volt)
  static const Color primary = Color(0xFFC3D601);
  static const Color primaryLime = Color(0xFFC3D601);
  static const Color primaryBlue = Color(0xFFC3D601); // Backward compatibility alias
  static Color get primaryBlueDark => _m(0xFF000000, 0xFFE5E7EB);
  static const Color primaryBlueLight = Color(0xFFD6E820);
  static const Color accentBlue = Color(0xFFC3D601);

  // Secondary & Dark Action Colors. En sombre, les fonds noirs (boutons, pastilles) deviennent un gris foncé qui se
  // détache du fond ; leur contenu reste blanc (textOnDark).
  static Color get secondary => _m(0xFF000000, 0xFF2E3036);
  static Color get black => _m(0xFF000000, 0xFF2E3036);
  static Color get secondaryLight => _m(0xFF333333, 0xFF3F4148);
  static Color get darkCard => _m(0xFF1A1A1A, 0xFF1F2024); // Dark Scoreboard & Sticky Pod
  static Color get darkDock => _m(0xFF141414, 0xFF1C1D21); // Floating Bottom Nav Bar Dock

  /// Encre : texte et icônes « noirs » en clair, presque blancs en sombre.
  static Color get ink => _m(0xFF000000, 0xFFF3F4F6);

  /// Texte ou icône posé sur un fond `black` / `secondary` (blanc dans les deux modes).
  static const Color onBlack = Color(0xFFFFFFFF);

  // Status & Utility Colors
  static const Color warning = Color(0xFFFBBF24);
  static const Color error = Color(0xFFEF4444);
  static const Color success = Color(0xFF10B981);
  static const Color liveRed = Color(0xFFEF4444);

  // App Canvas Background & Surfaces
  static Color get background => _m(0xFFFFFFFF, 0xFF0B0B0D);
  static Color get formBackground => _m(0xFFFFFFFF, 0xFF0B0B0D);
  static Color get surface => _m(0xFFFFFFFF, 0xFF17181B);
  static Color get cardBackground => _m(0xFFFFFFFF, 0xFF17181B);
  static Color get inputFill => _m(0xFFF7F7F7, 0xFF222328);
  static Color get cardBorder => _m(0xFFF0F2F5, 0xFF2A2B31);
  static Color get chipBackground => _m(0xFFF7F7F7, 0xFF222328);

  // Text Colors
  static Color get textPrimary => _m(0xFF111827, 0xFFF3F4F6);
  static Color get textSecondary => _m(0xFF6B7280, 0xFFA8ADB7);
  static Color get textTertiary => _m(0xFF9CA3AF, 0xFF7C818C);
  static const Color textOnPrimary = Color(0xFF000000); // Black text on lime green for contrast!
  static const Color textOnDark = Color(0xFFFFFFFF); // White text on black/dark surfaces

  // Border & Divider Colors
  static Color get border => _m(0xFFEEEEEE, 0xFF2C2E34);
  static Color get divider => _m(0xFFEEEEEE, 0xFF2C2E34);
  static Color get perforatedLine => _m(0xFFE0E0E0, 0xFF3A3C43);

  // Dark Theme Colors (fixes)
  static const Color darkBackground = Color(0xFF0B0B0D);
  static const Color darkSurface = Color(0xFF17181B);
  static const Color darkCardBackground = Color(0xFF1F2024);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkBorder = Color(0xFF334155);

  // Padel-specific Colors
  static const Color courtGreen = Color(0xFF059669);
  static Color get courtBackground => _m(0xFFF0FDF4, 0xFF0F2A1E);
  static const Color goldMedal = Color(0xFFD97706);
  static const Color accentGold = Color(0xFFC3D601);
  static const Color silverMedal = Color(0xFF9CA3AF);
  static const Color bronzeMedal = Color(0xFFDC2626);
}
