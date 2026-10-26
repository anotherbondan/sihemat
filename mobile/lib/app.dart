import 'package:flutter/material.dart';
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
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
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
