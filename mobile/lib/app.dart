import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/warnings/push_permission.dart';
import 'features/ledger/ledger_repository.dart';
import 'features/ledger/ledger_screen.dart';

import 'features/health/health_repository.dart';
import 'features/health/health_screen.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/profile_repository.dart';
import 'features/auth/consent_gate.dart';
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
    this.participantMode = const bool.fromEnvironment('PARTICIPANT_MODE'),
  }) : assert((auth == null) == (profiles == null));

  final HealthRepository repository;
  final AuthRepository? auth;
  final ProfileRepository? profiles;
  final LedgerRepository? ledger;
  final PushPermissionGateway? pushPermissions;
  final bool designMode;
  final bool participantMode;

  @override
  State<HebatApp> createState() => _HebatAppState();
}

class _HebatAppState extends State<HebatApp> with WidgetsBindingObserver {
  StreamSubscription<SessionUser?>? _subscription;
  StreamSubscription<void>? _pushChanges, _pushOpens;
  GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  String? _owner;
  LedgerRepository? _ledger;
  PushSession? _push;
  bool _deleted = false;
  bool _needsConsent = false;
  bool _loggingOut = false;
  bool _refreshingConsent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bind(widget.auth?.currentUid);
    _subscription = widget.auth?.changes.listen((user) {
      if (mounted && user?.uid != _owner) {
        setState(() => _bind(user?.uid));
      }
    });
    if (widget.pushPermissions case final NativePushPermission native) {
      _pushChanges = native.changes.stream.listen(
        (_) => _push?.sync().catchError((Object _) {}),
      );
      _pushOpens = native.opens.stream.listen((_) => _openWarnings());
      native.opened().then((opened) {
        if (mounted && opened) _openWarnings();
      });
    }
  }

  void _openWarnings() {
    if (_owner != null && _ledger != null) {
      _navigator.currentState?.pushNamed(
        '/warnings',
        arguments: {'push': _push},
      );
    }
  }

  void _bind(String? uid) {
    _push?.closed = true;
    if (_ledger is SessionLedgerRepository) _ledger?.close();
    _deleted = false;
    _needsConsent = false;
    _navigator = GlobalKey<NavigatorState>();
    _owner = uid;
    _ledger = widget.ledger;
    if (uid != null && widget.auth != null && widget.ledger != null) {
      _ledger = SessionLedgerRepository(
        widget.ledger!,
        widget.auth!,
        uid,
        onConsentRequired: () => _refreshConsent(uid),
      );
    }
    _push = uid != null && _ledger != null && widget.pushPermissions != null
        ? PushSession(
            _ledger!,
            widget.pushPermissions!,
            store: widget.pushPermissions is NativePushPermission
                ? SecureSessionStore(
                    'hebat.push.${const String.fromEnvironment('FIREBASE_PROJECT_ID')}.$uid',
                  )
                : null,
          )
        : null;
  }

  void _refreshConsent(String uid) {
    if (_refreshingConsent ||
        _needsConsent ||
        _loggingOut ||
        !mounted ||
        _owner != uid) {
      return;
    }
    _refreshingConsent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshingConsent = false;
      if (mounted && _owner == uid) {
        FocusManager.instance.primaryFocus?.unfocus();
        unawaited(
          const MethodChannel(
            'hebat/voice-input',
          ).invokeMethod<void>('cancel').catchError((Object _) {}),
        );
        setState(() => _needsConsent = true);
      }
    });
  }

  Future<void> _logout() async {
    _loggingOut = true;
    try {
      try {
        await _push?.revoke();
      } on LedgerFailure catch (failure) {
        if (failure != LedgerFailure.consentRequired) rethrow;
        // Revocation is identity-only: refusing a new notice must not trap a login.
        await widget.ledger?.save(
          LedgerOperation('POST', 'session/logout', {}),
        );
        await _push?.store?.clear();
      }
      await widget.auth?.signOut();
    } finally {
      _loggingOut = false;
    }
  }

  Future<void> _deletedLogout() async {
    setState(() {
      _deleted = true;
      _push?.closed = true;
      _ledger?.close();
    });
    await widget.auth?.signOut();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _push?.sync().catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    _pushChanges?.cancel();
    _pushOpens?.cancel();
    _push?.closed = true;
    widget.repository.close();
    widget.profiles?.close();
    widget.ledger?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    // Replacing the navigator disposes every old-owner route and pending form.
    key: ValueKey(_owner),
    navigatorKey: _navigator,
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
    onGenerateRoute: _onGenerateRoute,
    builder: (context, child) => _deleted
        ? Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  try {
                    await _deletedLogout();
                  } catch (_) {
                    /* Remain on the closed-account screen for retry. */
                  }
                },
                child: const Text('Akun dihapus. Tutup sesi'),
              ),
            ),
          )
        : Stack(
            fit: StackFit.expand,
            children: [
              Offstage(offstage: _needsConsent, child: child!),
              if (_needsConsent && _ledger != null)
                Positioned.fill(
                  child: ConsentGate(
                    repository: _ledger!,
                    logout: _logout,
                    child: const SizedBox(),
                    onAccepted: () {
                      if (mounted) setState(() => _needsConsent = false);
                    },
                  ),
                ),
            ],
          ),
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
            ledger: _ledger,
            pushPermissions: widget.pushPermissions,
            pushSession: _push,
            logout: _logout,
            participantMode: widget.participantMode,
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
            repository: _ledger!,
            logout: _logout,
            pushPermissions: widget.pushPermissions,
            pushSession: _push,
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
            repository: _ledger!,
            initialProjection: args['initialProjection'] == true,
            close: () => Navigator.of(context).pop(),
          ),
        );
      case '/assistant':
        if (widget.ledger == null) return null;
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => AssistantScreen(
            repository: _ledger!,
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
            repository: _ledger!,
            push: args['push'] as PushSession?,
            resume: args['resume'] as int? ?? 0,
            close: () => Navigator.of(context).pop(),
          ),
        );
      case '/profile':
        if (widget.auth == null || widget.profiles == null) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Profil akun')),
              body: const Center(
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
            logout: _logout,
            ledger: _ledger,
            deletedLogout: _deletedLogout,
          ),
        );
      default:
        return null;
    }
  }
}
