import 'package:flutter/material.dart';
import 'features/warnings/push_permission.dart';
import 'features/ledger/ledger_repository.dart';
import 'features/ledger/ledger_screen.dart';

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
    this.designMode = false,
  }) : assert((auth == null) == (profiles == null));

  final HealthRepository repository;
  final AuthRepository? auth;
  final ProfileRepository? profiles;
  final LedgerRepository? ledger;
  final PushPermissionGateway? pushPermissions;
  final bool designMode;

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
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF66202E)),
      scaffoldBackgroundColor: const Color(0xFFEFE6DA),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFEFE6DA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: Color(0xFF2A1418),
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFFFBF7F1),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFDCCFC0)),
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Color(0xFF2A1418)),
        bodyMedium: TextStyle(color: Color(0xFF2A1418)),
        bodySmall: TextStyle(color: Color(0xFF6B5A57)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(Color(0xFF66202E)),
          foregroundColor: WidgetStatePropertyAll(Colors.white),
          minimumSize: WidgetStatePropertyAll(Size(0, 44)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(Color(0xFF66202E)),
          minimumSize: WidgetStatePropertyAll(Size(0, 44)),
          side: WidgetStatePropertyAll(BorderSide(color: Color(0xFF66202E))),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
        ),
      ),
      useMaterial3: true,
    ),
    home: widget.designMode && widget.ledger != null
        ? LedgerScreen(
            repository: widget.ledger!,
            logout: () async {},
            pushPermissions: widget.pushPermissions,
          )
        : widget.auth == null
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
