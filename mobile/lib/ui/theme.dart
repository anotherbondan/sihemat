import 'package:flutter/material.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

const hebatPrimary = Color(0xFFA34832);
final hebatColors = shad.ColorSchemes.lightZinc.copyWith(
  primary: () => hebatPrimary,
  ring: () => hebatPrimary,
);

final hebatShadcnTheme = shad.ThemeData(colorScheme: hebatColors, radius: 0.5);

/// Native controls keep their tested behavior and use the same shadcn tokens.
final hebatMaterialTheme = ThemeData(
  useMaterial3: true,
  fontFamily: 'GeistSans',
  package: 'shadcn_flutter',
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
  appBarTheme: AppBarTheme(
    backgroundColor: hebatColors.background,
    foregroundColor: hebatColors.foreground,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: hebatColors.background,
    surfaceTintColor: Colors.transparent,
    indicatorColor: hebatColors.accent,
    elevation: 0,
  ),
  cardTheme: CardThemeData(
    color: hebatColors.card,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: hebatColors.border),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: hebatColors.background,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: hebatColors.input),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: hebatColors.ring, width: 2),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
);

/// Also supports isolated feature routes, previews and widget tests.
class HebatShadcn extends StatelessWidget {
  const HebatShadcn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<shad.Theme>() != null) {
      return child;
    }
    return shad.ShadcnLayer(
      theme: hebatShadcnTheme,
      themeMode: shad.ThemeMode.light,
      enableThemeAnimation: false,
      child: child,
    );
  }
}
