import 'package:flutter/material.dart';

class AppColors {
  // Primary Brand Colors (Lime / Padel Volt)
  static const Color primary = Color(0xFFC3D601);
  static const Color primaryLime = Color(0xFFC3D601);
  static const Color primaryBlue = Color(0xFFC3D601); // Backward compatibility alias
  static const Color primaryBlueDark = Color(0xFF000000);
  static const Color primaryBlueLight = Color(0xFFD6E820);
  static const Color accentBlue = Color(0xFFC3D601);

  // Secondary & Dark Action Colors
  static const Color secondary = Color(0xFF000000); // Black buttons & secondary elements
  static const Color black = Color(0xFF000000);
  static const Color secondaryLight = Color(0xFF333333);
  static const Color darkCard = Color(0xFF1A1A1A); // Dark Scoreboard & Sticky Pod
  static const Color darkDock = Color(0xFF141414); // Floating Bottom Nav Bar Dock

  // Status & Utility Colors
  static const Color warning = Color(0xFFFBBF24);
  static const Color error = Color(0xFFEF4444);
  static const Color success = Color(0xFF10B981);
  static const Color liveRed = Color(0xFFEF4444);

  // App Canvas Background & Surfaces
  static const Color background = Color(0xFFFFFFFF);     // App Canvas ALWAYS #FFFFFF
  static const Color formBackground = Color(0xFFFFFFFF); // Form Canvas ALWAYS #FFFFFF
  static const Color surface = Color(0xFFFFFFFF);        // Crisp Pure White Cards & Surfaces
  static const Color cardBackground = Color(0xFFFFFFFF); // Crisp Pure White Cards
  static const Color inputFill = Color(0xFFF7F7F7);      // Input fields are #F7F7F7
  static const Color cardBorder = Color(0xFFF0F2F5);     // Modern micro-border for crisp card separation
  static const Color chipBackground = Color(0xFFF7F7F7); // Chips & inner icon badges

  // Text Colors
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textTertiary = Color(0xFF9CA3AF);
  static const Color textOnPrimary = Color(0xFF000000);  // Black text on lime green for contrast!
  static const Color textOnDark = Color(0xFFFFFFFF);     // White text on black/dark surfaces

  // Border & Divider Colors
  static const Color border = Color(0xFFEEEEEE);
  static const Color divider = Color(0xFFEEEEEE);
  static const Color perforatedLine = Color(0xFFE0E0E0);

  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkCardBackground = Color(0xFF1A1A1A);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkBorder = Color(0xFF334155);

  // Padel-specific Colors
  static const Color courtGreen = Color(0xFF059669);
  static const Color courtBackground = Color(0xFFF0FDF4);
  static const Color goldMedal = Color(0xFFD97706);
  static const Color accentGold = Color(0xFFC3D601);
  static const Color silverMedal = Color(0xFF9CA3AF);
  static const Color bronzeMedal = Color(0xFFDC2626);
}
