import 'package:flutter/material.dart';
import 'features/warnings/push_permission.dart';
import 'features/ledger/ledger_repository.dart';
import 'features/ledger/ledger_screen.dart';

import 'features/health/health_repository.dart';
import 'features/health/health_screen.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/profile_repository.dart';
import 'features/assistant/assistant_screen.dart';
import 'features/planning/planning_screen.dart';
import 'features/warnings/warnings_screen.dart';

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
    onGenerateRoute: _onGenerateRoute,
    initialRoute: widget.designMode && widget.ledger != null
        ? '/home'
        : widget.auth == null
        ? '/health'
        : '/login',
  );

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/login':
        if (widget.auth == null || widget.profiles == null) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => HealthScreen(repository: widget.repository),
          );
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => AuthGate(
            auth: widget.auth!,
            profiles: widget.profiles!,
            health: widget.repository,
            ledger: widget.ledger,
            pushPermissions: widget.pushPermissions,
          ),
        );
      case '/health':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => HealthScreen(repository: widget.repository),
        );
      case '/home':
        if (widget.ledger == null) return null;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => LedgerScreen(
            repository: widget.ledger!,
            logout: widget.auth?.signOut ?? () async {},
            pushPermissions: widget.pushPermissions,
          ),
        );
      case '/planning':
        if (widget.ledger == null) return null;
        final args = settings.arguments is Map
            ? settings.arguments as Map
            : const <dynamic, dynamic>{};
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => PlanningScreen(
            repository: widget.ledger!,
            initialProjection: args['initialProjection'] == true,
            close: () => Navigator.of(context).pop(),
          ),
        );
      case '/assistant':
        if (widget.ledger == null) return null;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => AssistantScreen(
            repository: widget.ledger!,
            close: () => Navigator.of(context).pop(),
            manual: () => Navigator.of(context).pop(true),
          ),
        );
      case '/warnings':
        if (widget.ledger == null) return null;
        final args = settings.arguments is Map
            ? settings.arguments as Map
            : const <dynamic, dynamic>{};
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => WarningsScreen(
            repository: widget.ledger!,
            push: args['push'] as PushSession?,
            resume: args['resume'] as int? ?? 0,
            close: () => Navigator.of(context).pop(),
          ),
        );
      case '/profile':
        if (widget.auth == null || widget.profiles == null) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(
              appBar: AppBar(title: Text('Profil akun')),
              body: Center(
                child: Text('Profil belum tersedia pada mode desain.'),
              ),
            ),
          );
        }
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ProfileScreen(
            auth: widget.auth!,
            profiles: widget.profiles!,
          ),
        );
      default:
        return null;
    }
  }
}
