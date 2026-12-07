import 'package:flutter/material.dart';

/// Warm Hospitality & Culinary Ledger color palette and semantic tokens.
class AppColors {
  // Brand & Hospitality Primary Palette
  static const Color primary = Color(0xFF0F766E); // Deep Sage/Teal 700
  static const Color primaryDark = Color(0xFF115E59); // Teal 800
  static const Color primaryLight = Color(0xFF14B8A6); // Teal 500
  static const Color accentBlue = Color(0xFF0284C7); // Sky 600 (Drinks/Sync)
  static const Color accentWarm = Color(0xFFEA580C); // Warm Terracotta (Meals)
  static const Color secondary = Color(0xFF0284C7); // Sky 600

  // Semantic Status Colors
  static const Color success = Color(0xFF10B981); // Emerald 500
  static const Color warning = Color(0xFFF59E0B); // Amber 500
  static const Color danger = Color(0xFFEF4444); // Red 500
  static const Color info = Color(0xFF0EA5E9); // Sky 500

  // Light Mode Surfaces & Warm Cream Neutrals
  static const Color lightBackground = Color(0xFFFAF8F5); // Warm Cream
  static const List<Color> lightPageGradientColors = [
    Color(0xFFFAF8F5), // Warm Cream
    Color(0xFFFFF7ED), // Soft Warm Peach
    Color(0xFFF0FDF4), // Soft Fresh Mint
  ];
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF5F2EC); // Warm Stone 100
  static const Color lightBorder = Color(0xFFE7E2D8); // Warm Stone 200
  static const Color lightTextPrimary = Color(0xFF1F1A17); // Deep Espresso
  static const Color lightTextSecondary = Color(0xFF6D625B); // Warm Taupe

  // Dark Mode Surfaces & Espresso Neutrals
  static const Color darkBackground = Color(0xFF141210); // Espresso Black
  static const List<Color> darkPageGradientColors = [
    Color(0xFF141210), // Espresso Black
    Color(0xFF1C1917), // Warm Charcoal
    Color(0xFF111C1A), // Deep Sage Shadow
  ];
  static const Color darkSurface = Color(0xFF1F1B18); // Warm Espresso Card
  static const Color darkSurfaceAlt = Color(0xFF2D2723);
  static const Color darkBorder = Color(0xFF332D28);
  static const Color darkTextPrimary = Color(0xFFFAF8F5); // Warm Off-White
  static const Color darkTextSecondary = Color(0xFFA89F96); // Warm Muted

  // Persistent Sidebar Surface
  static const Color sidebarBg = Color(0xFF1C1917);
  static const Color sidebarBgDark = Color(0xFF12100E);

  // Legacy aliases preserved for incremental migration compatibility
  static const Color headerDarkTeal = primaryDark;
  static const Color headerLightWave = lightBorder;
  static const Color background = lightBackground;
  static const Color bottomOrange = Color(0xFFDEB082);
  static const Color bottomTeal = primary;
  static const Color closeButtonRed = danger;
  static const Color textPrimary = lightTextPrimary;
  static const Color textSecondary = lightTextSecondary;
}

/// Theme-aware semantic colors exposed via `Theme.of(context).extension<AppSemanticColors>()`.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color surfaceCard;
  final Color surfaceSubtle;
  final Color border;
  final Color textPrimary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color sidebarBg;
  final Color tableHeaderBg;
  final Color tableStripeBg;
  final Color editHighlightBg;
  final Color deleteHighlightBg;

  const AppSemanticColors({
    required this.surfaceCard,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.sidebarBg,
    required this.tableHeaderBg,
    required this.tableStripeBg,
    required this.editHighlightBg,
    required this.deleteHighlightBg,
  });

  static const AppSemanticColors light = AppSemanticColors(
    surfaceCard: AppColors.lightSurface,
    surfaceSubtle: AppColors.lightSurfaceAlt,
    border: AppColors.lightBorder,
    textPrimary: AppColors.lightTextPrimary,
    textMuted: AppColors.lightTextSecondary,
    success: AppColors.success,
    warning: AppColors.warning,
    danger: AppColors.danger,
    info: AppColors.info,
    sidebarBg: AppColors.lightSurface,
    tableHeaderBg: Color(0xFF115E59), // Deep Sage Teal Header
    tableStripeBg: Color(0xFFFAF8F5), // Warm Cream Stripe
    editHighlightBg: Color(0xFFFEF3C7),
    deleteHighlightBg: Color(0xFFFEE2E2),
  );

  static const AppSemanticColors dark = AppSemanticColors(
    surfaceCard: AppColors.darkSurface,
    surfaceSubtle: Color(0xFF26211D),
    border: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textMuted: AppColors.darkTextSecondary,
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF38BDF8),
    sidebarBg: AppColors.darkSurface,
    tableHeaderBg: Color(0xFF0F2926),
    tableStripeBg: Color(0xFF1A1714),
    editHighlightBg: Color(0xFF422006),
    deleteHighlightBg: Color(0xFF450A0A),
  );

  @override
  AppSemanticColors copyWith({
    Color? surfaceCard,
    Color? surfaceSubtle,
    Color? border,
    Color? textPrimary,
    Color? textMuted,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? sidebarBg,
    Color? tableHeaderBg,
    Color? tableStripeBg,
    Color? editHighlightBg,
    Color? deleteHighlightBg,
  }) {
    return AppSemanticColors(
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      sidebarBg: sidebarBg ?? this.sidebarBg,
      tableHeaderBg: tableHeaderBg ?? this.tableHeaderBg,
      tableStripeBg: tableStripeBg ?? this.tableStripeBg,
      editHighlightBg: editHighlightBg ?? this.editHighlightBg,
      deleteHighlightBg:
          deleteHighlightBg ?? this.deleteHighlightBg,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      sidebarBg: Color.lerp(sidebarBg, other.sidebarBg, t)!,
      tableHeaderBg: Color.lerp(tableHeaderBg, other.tableHeaderBg, t)!,
      tableStripeBg: Color.lerp(tableStripeBg, other.tableStripeBg, t)!,
      editHighlightBg: Color.lerp(editHighlightBg, other.editHighlightBg, t)!,
      deleteHighlightBg:
          Color.lerp(deleteHighlightBg, other.deleteHighlightBg, t)!,
    );
  }
}

/// Convenience helper for reading [AppSemanticColors] from [BuildContext].
extension AppThemeContext on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}

/// Legacy no-op / subtle background painter kept only for backward compatibility.
class BackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

/// Legacy header wave clipper kept for compatibility if referenced.
class HeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height);
    path.lineTo(size.width, size.height);
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
