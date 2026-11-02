import 'package:flutter/material.dart';

/// A quiet, warm palette for checking personal cash flow in daylight.
abstract final class HebatColors {
  static const background = Color(0xFFF5F1EA);
  static const surface = Color(0xFFFCF9F4);
  static const ink = Color(0xFF29251F);
  static const muted = Color(0xFF716B62);
  static const accent = Color(0xFF633F36);
  static const border = Color(0xFFE4DDD3);
  static const warning = Color(0xFF875518);
  static const warningSurface = Color(0xFFF7EBCF);
  static const error = Color(0xFFAA332B);
  static const positive = Color(0xFF416C58);
}

abstract final class HebatTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: HebatColors.accent,
      brightness: Brightness.light,
      surface: HebatColors.surface,
      error: HebatColors.error,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: HebatColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: HebatColors.background,
        foregroundColor: HebatColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: HebatColors.surface,
        indicatorColor: HebatColors.warningSurface,
        height: 72,
        labelTextStyle: WidgetStatePropertyAll(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        color: HebatColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: HebatColors.border),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: HebatColors.ink,
          fontSize: 26,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: TextStyle(
          color: HebatColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: HebatColors.ink, fontSize: 16),
        bodyMedium: TextStyle(color: HebatColors.ink, fontSize: 14),
        bodySmall: TextStyle(color: HebatColors.muted, fontSize: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: HebatColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: HebatColors.accent,
          foregroundColor: HebatColors.surface,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: HebatColors.accent,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: HebatColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
