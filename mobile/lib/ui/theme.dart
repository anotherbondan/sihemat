import 'package:flutter/material.dart';

const hebatPrimary = Color(0xFF641F2D);
const hebatDeep = Color(0xFF4C1722);
const hebatInk = Color(0xFF291E21);
const hebatSoft = Color(0xFFFAF5F6);
const hebatAccent = Color(0xFFF5E8EB);
const hebatBorder = Color(0xFFEFE4E7);
const hebatHeaderGradient = LinearGradient(colors: [hebatDeep, hebatPrimary]);
const hebatColors = (
  primary: hebatPrimary,
  ring: hebatPrimary,
  foreground: hebatInk,
  mutedForeground: Color(0xFF786B70),
  border: hebatBorder,
  input: Color(0xFFE5D7DC),
  accent: hebatAccent,
  primaryForeground: Color(0xFFFAFAFA),
  accentForeground: Color(0xFF18181B),
  secondary: Color(0xFFF4F4F5),
  secondaryForeground: Color(0xFF18181B),
  background: Colors.white,
  card: Colors.white,
  muted: Color(0xFFF4F4F5),
  destructive: Color(0xFFEF4444),
);

/// Shared Material controls retain the established maroon/white palette.
final hebatMaterialTheme = ThemeData(
  useMaterial3: true,
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: hebatPrimary,
    selectionHandleColor: hebatPrimary,
    selectionColor: hebatPrimary.withValues(alpha: 0.3),
  ),
  fontFamily: 'GeistSans',
  textTheme: const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleLarge: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleMedium: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleSmall: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5),
    bodyMedium: TextStyle(fontSize: 16, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, height: 1.5),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.5,
    ),
    labelMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.5,
    ),
    labelSmall: TextStyle(fontSize: 12, height: 1.5),
  ),
  colorScheme: ColorScheme.fromSeed(seedColor: hebatColors.primary).copyWith(
    primary: hebatColors.primary,
    onPrimary: hebatColors.primaryForeground,
    primaryContainer: hebatColors.accent,
    onPrimaryContainer: hebatColors.accentForeground,
    secondary: hebatColors.secondaryForeground,
    onSecondary: hebatColors.secondary,
    secondaryContainer: hebatColors.secondary,
    onSecondaryContainer: hebatColors.secondaryForeground,
    surface: hebatColors.background,
    onSurface: hebatColors.foreground,
    onSurfaceVariant: hebatColors.mutedForeground,
    surfaceContainerLowest: hebatColors.background,
    surfaceContainerLow: hebatColors.card,
    surfaceContainer: hebatColors.muted,
    surfaceContainerHigh: hebatColors.muted,
    surfaceContainerHighest: hebatColors.accent,
    outline: hebatColors.input,
    outlineVariant: hebatColors.border,
    error: hebatColors.destructive,
    onError: hebatColors.primaryForeground,
  ),
  scaffoldBackgroundColor: hebatColors.background,
  dividerTheme: const DividerThemeData(color: hebatBorder, thickness: 1),
  chipTheme: ChipThemeData(
    backgroundColor: hebatSoft,
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    labelStyle: const TextStyle(
      color: hebatInk,
      fontSize: 14,
      fontFamily: 'GeistSans',
    ),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? hebatPrimary : hebatSoft,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Colors.white : hebatInk,
      ),
      side: const WidgetStatePropertyAll(BorderSide.none),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  ),
  appBarTheme: AppBarTheme(
    backgroundColor: hebatDeep,
    foregroundColor: Colors.white,
    centerTitle: true,
    toolbarHeight: 76,
    titleTextStyle: const TextStyle(
      fontFamily: 'GeistSans',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: Colors.white,
    ),
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: hebatColors.background,
    surfaceTintColor: Colors.transparent,
    indicatorColor: hebatAccent,
    height: 78,
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        color: states.contains(WidgetState.selected)
            ? hebatPrimary
            : hebatColors.mutedForeground,
      ),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        fontSize: 12,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w600
            : FontWeight.w400,
        color: states.contains(WidgetState.selected)
            ? hebatPrimary
            : hebatColors.mutedForeground,
      ),
    ),
    elevation: 0,
  ),
  cardTheme: CardThemeData(
    color: hebatColors.card,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: hebatColors.border),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: hebatColors.background,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    hintStyle: const TextStyle(color: Color(0xFF8B8185), fontSize: 14),
    helperStyle: const TextStyle(fontSize: 12, color: Color(0xFF786B70)),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: Color(0xFFCEC6C9)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: hebatColors.ring, width: 1.5),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: hebatBorder),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: hebatColors.destructive),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: hebatColors.destructive, width: 1.5),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(52, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(52, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
);
