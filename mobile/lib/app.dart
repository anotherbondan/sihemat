import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/warnings/push_permission.dart';
import 'features/ledger/ledger_repository.dart';

import 'features/health/health_repository.dart';
import 'features/health/health_screen.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/profile_repository.dart';

class HebatApp extends StatefulWidget {
  const HebatApp({
    super.key,
    required this.repository,
    this.auth,
    this.profiles,
    this.ledger,
    this.pushPermissions,
  }) : assert((auth == null) == (profiles == null));

  final HealthRepository repository;
  final AuthRepository? auth;
  final ProfileRepository? profiles;
  final LedgerRepository? ledger;
  final PushPermissionGateway? pushPermissions;

  @override
  State<HebatApp> createState() => _HebatAppState();
}

class _HebatAppState extends State<HebatApp> {
  @override
  void dispose() {
    widget.repository.close();
    widget.profiles?.close();
    widget.ledger?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HEBAT',
    locale: const Locale('id', 'ID'),
    supportedLocales: const [Locale('id', 'ID')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFA34832))
          .copyWith(
            primary: const Color(0xFFA34832),
            onPrimary: const Color(0xFFFFFFFF),
            primaryContainer: const Color(0xFFFBEAE4),
            onPrimaryContainer: const Color(0xFF733826),
            secondary: const Color(0xFF5F6874),
            onSecondary: const Color(0xFFFFFFFF),
            secondaryContainer: const Color(0xFFF1F3F6),
            onSecondaryContainer: const Color(0xFF333A44),
            surface: const Color(0xFFFFFFFF),
            onSurface: const Color(0xFF24282F),
            onSurfaceVariant: const Color(0xFF646E7B),
            surfaceContainerLowest: const Color(0xFFFFFFFF),
            surfaceContainerLow: const Color(0xFFF8F9FB),
            surfaceContainer: const Color(0xFFF1F3F6),
            surfaceContainerHigh: const Color(0xFFEBEEF2),
            surfaceContainerHighest: const Color(0xFFE4E8ED),
            outline: const Color(0xFF949CA8),
            outlineVariant: const Color(0xFFE2E6EC),
          ),
      scaffoldBackgroundColor: const Color(0xFFFFFFFF),
      visualDensity: VisualDensity.standard,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF24282F),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color(0xFFFBEAE4),
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x12242F40),
        elevation: 2,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE2E6EC)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      useMaterial3: true,
    ),
    home: widget.auth == null
        ? HealthScreen(repository: widget.repository)
        : AuthGate(
            auth: widget.auth!,
            profiles: widget.profiles!,
            health: widget.repository,
            ledger: widget.ledger,
            pushPermissions: widget.pushPermissions,
          ),
  );
}
