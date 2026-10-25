import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'features/health/health_repository.dart';
import 'features/auth/auth_repository.dart';
import 'features/auth/profile_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final health = HttpHealthRepository.fromEnvironment();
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
