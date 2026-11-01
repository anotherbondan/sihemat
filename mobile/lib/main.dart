import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'features/ledger/ledger_repository.dart';

import 'app.dart';
import 'features/warnings/push_permission.dart';
import 'features/health/health_repository.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/profile_repository.dart';
import 'design/design_ledger_repository.dart';

const designMode = bool.fromEnvironment('DESIGN_MODE', defaultValue: false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final health = HttpHealthRepository.fromEnvironment();
    if (designMode) {
      runApp(
        HebatApp(
          repository: health,
          ledger: DesignLedgerRepository(),
          designMode: true,
        ),
      );
      return;
    }
    AuthRepository auth;
    try {
      auth = await FirebaseAuthRepository.fromEnvironment();
    } catch (_) {
      auth = UnavailableAuthRepository();
    }
    runApp(
      HebatApp(
        repository: health,
        auth: auth,
        pushPermissions: NativePushPermission(),
        ledger: HttpLedgerRepository(
          baseUrl: health.baseUrl,
          auth: auth,
          client: http.Client(),
        ),
        profiles: HttpProfileRepository(
          baseUrl: health.baseUrl,
          auth: auth,
          client: http.Client(),
        ),
      ),
    );
  } on FormatException {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Konfigurasi alamat backend tidak valid.')),
        ),
      ),
    );
  }
}
