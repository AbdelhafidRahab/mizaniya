import 'package:flutter/material.dart';

/// Mizaniya design tokens — Emerald Vault brand on crisp obsidian dark and
/// soft alabaster light surfaces.
abstract final class AppColors {
  // Brand (Emerald Vault)
  static const Color primary = Color(0xFF059669);
  static const Color primaryDark = Color(0xFF047857);
  static const Color primaryTint = Color(0xFFD1FAE5);
  static const Color primaryOnDark = Color(0xFF10B981);
  static const Color primaryContainerDark = Color(0xFF0D3326);
  static const Color ink = Color(0xFF0F1714);

  // Semantic finance accents
  static const Color income = Color(0xFF059669);
  static const Color incomeTint = Color(0xFFD1FAE5);
  static const Color expense = Color(0xFFE11D48);
  static const Color expenseDark = Color(0xFFFB7185);
  static const Color expenseTint = Color(0xFFFFE4E6);
  static const Color transfer = Color(0xFF4F46E5);
  static const Color transferTint = Color(0xFFE0E7FF);
  static const Color amber = Color(0xFFD97706);
  static const Color amberTint = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorDark = Color(0xFFF87171);

  // Light surfaces
  static const Color background = Color(0xFFF5F7F6);
  static const Color surface = Color(0xFFFFFFFF);

  // Light text
  static const Color textPrimary = Color(0xFF0F1714);
  static const Color textSecondary = Color(0xFF4B5B54);
  static const Color textMuted = Color(0xFF7D8F87);

  // Light borders
  static const Color border = Color(0xFFE2E8E5);
  static const Color borderStrong = Color(0xFFC7D3CE);

  // Dark surfaces (obsidian vault)
  static const Color darkBackground = Color(0xFF090D0B);
  static const Color darkNavBar = Color(0xFF0E1412);
  static const Color darkSurface = Color(0xFF131A17);
  static const Color darkSurfaceElevated = Color(0xFF1B2420);

  // Dark text
  static const Color darkTextPrimary = Color(0xFFF3F7F5);
  static const Color darkTextSecondary = Color(0xFF9CB0A7);
  static const Color darkTextMuted = Color(0xFF667A71);

  // Dark borders
  static const Color darkBorder = Color(0xFF222E29);
  static const Color darkBorderStrong = Color(0xFF32423B);
}
