import 'package:flutter/material.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

const hebatPrimary = Color(0xFF641F2D);
const hebatDeep = Color(0xFF4C1722);
const hebatInk = Color(0xFF291E21);
const hebatSoft = Color(0xFFFAF5F6);
const hebatAccent = Color(0xFFF5E8EB);
const hebatBorder = Color(0xFFEFE4E7);
const hebatHeaderGradient = LinearGradient(colors: [hebatDeep, hebatPrimary]);
final hebatColors = shad.ColorSchemes.lightZinc.copyWith(
  primary: () => hebatPrimary,
  ring: () => hebatPrimary,
  foreground: () => hebatInk,
  mutedForeground: () => const Color(0xFF786B70),
  border: () => hebatBorder,
  input: () => const Color(0xFFE5D7DC),
  accent: () => hebatAccent,
);

final hebatShadcnTheme = shad.ThemeData(colorScheme: hebatColors, radius: 1);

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
      package: 'shadcn_flutter',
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
      package: 'shadcn_flutter',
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
