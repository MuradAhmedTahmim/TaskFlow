import 'package:flutter/material.dart';

/// "Ocean blue" palette.
class AppColors {
  static const brand = Color(0xFF2563EB); // blue-600
  static const brandLight = Color(0xFF3B82F6); // blue-500, primary in dark mode
  static const sky = Color(0xFF0EA5E9); // secondary accent
  static const navy = Color(0xFF0F2A5C); // sidebar (light mode)
  static const navyDeep = Color(0xFF0B1628); // sidebar (dark mode)

  static const todo = Color(0xFF64748B);
  static const inProgress = Color(0xFF2563EB);
  static const completed = Color(0xFF16A34A);
  static const overdue = Color(0xFFDC2626);
  static const warning = Color(0xFFD97706);

  /// Brand gradient used on the sign-in panel.
  static const heroGradient = [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0EA5E9)];

  static Color sidebar(Brightness b) => b == Brightness.dark ? navyDeep : navy;

  static Color taskStatus(String s) => switch (s) {
        'in_progress' => inProgress,
        'completed' => completed,
        _ => todo,
      };

  static Color projectStatus(String s) => switch (s) {
        'active' => inProgress,
        'on_hold' => warning,
        'completed' => completed,
        _ => const Color(0xFF7C3AED),
      };

  static Color priority(String p) => switch (p) {
        'low' => const Color(0xFF0D9488),
        'medium' => sky,
        'high' => warning,
        'urgent' => overdue,
        _ => todo,
      };
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  // Pin the key colours so buttons are the exact brand blue, not a muted tone.
  final scheme = base.copyWith(
    primary: isDark ? AppColors.brandLight : AppColors.brand,
    onPrimary: Colors.white,
    primaryContainer: isDark ? const Color(0xFF1E3A8A) : const Color(0xFFDBEAFE),
    onPrimaryContainer: isDark ? const Color(0xFFDBEAFE) : const Color(0xFF1E3A8A),
    secondary: AppColors.sky,
    onSecondary: Colors.white,
    surface: isDark ? const Color(0xFF111C30) : Colors.white,
    surfaceContainerHighest: isDark ? const Color(0xFF1E2B42) : const Color(0xFFE2E8F0),
    outlineVariant: isDark ? const Color(0xFF26354F) : const Color(0xFFDCE3EE),
  );
  final pageBg = isDark ? const Color(0xFF0A1220) : const Color(0xFFF3F7FC);

  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: pageBg,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: isDark ? const Color(0xFF111C30) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: isDark ? 0.9 : 0.8)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: isDark ? const Color(0xFF2B3B57) : const Color(0xFFCBD5E1)),
      ),
      isDense: true,
      filled: true,
      fillColor: isDark ? const Color(0xFF16223A) : Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: isDark ? const Color(0xFF131F35) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    appBarTheme: AppBarTheme(
      backgroundColor: pageBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
  );
}

/// Theme for the navy sidebar / drawer: always light text on a dark surface.
ThemeData buildSidebarTheme(Brightness pageBrightness) {
  final t = buildTheme(Brightness.dark);
  final bg = AppColors.sidebar(pageBrightness);
  return t.copyWith(
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    drawerTheme: DrawerThemeData(backgroundColor: bg),
    dividerTheme: const DividerThemeData(color: Color(0x26FFFFFF)),
    listTileTheme: ListTileThemeData(
      iconColor: Colors.white.withValues(alpha: 0.72),
      textColor: Colors.white.withValues(alpha: 0.85),
      selectedColor: Colors.white,
      selectedTileColor: Colors.white.withValues(alpha: 0.14),
    ),
  );
}
