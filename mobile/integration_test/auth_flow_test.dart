import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

Future<void> waitFor(WidgetTester tester, String text) async {
  for (var i = 0; i < 80 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(find.text(text), findsOneWidget);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'local Firebase -> backend -> profile; logout and account switch',
    (tester) async {
      const store = SecureSessionStore('hebat.auth.m1.synthetic-test');
      await store.clear();
      var subject = 'synthetic-android-a';
      FirebaseAuthRepository createAuth() => FirebaseAuthRepository(
        config: const AuthConfig(
          mode: 'emulator',
          projectId: 'demo-hebat',
          apiKey: 'synthetic',
        ),
        client: http.Client(),
        store: store,
        credential: () async => jsonEncode({
          'sub': subject,
          'email': '$subject@example.invalid',
          'email_verified': true,
        }),
      );
      final auth = createAuth();
      final base = Uri.parse(
        const String.fromEnvironment(
          'AUTH_API_BASE_URL',
          defaultValue: 'http://10.0.2.2:8001',
        ),
      );
      final profiles = HttpProfileRepository(
        baseUrl: base,
        auth: auth,
        client: http.Client(),
      );
      await tester.pumpWidget(
        HebatApp(
          repository: HttpHealthRepository(
            baseUrl: base,
            client: http.Client(),
          ),
          auth: auth,
          profiles: profiles,
        ),
      );
      await waitFor(tester, 'Masuk dengan Google');
      await tester.tap(find.text('Masuk dengan Google'));
      await waitFor(tester, 'Akun terhubung');
      final firstUid = auth.currentUid;
      expect(firstUid, isNotNull);
      expect(find.text('Zona waktu: Asia/Jakarta'), findsOneWidget);
      // A second repository restores only from the actual platform secure store.
      final restored = createAuth();
      await restored.restore();
      expect(restored.currentUid, firstUid);
      final restoredProfiles = HttpProfileRepository(
        baseUrl: base,
        auth: restored,
        client: http.Client(),
      );
      expect((await restoredProfiles.load()).timezone, 'Asia/Jakarta');
      restoredProfiles.close();
      restored.close();
      await tester.tap(find.text('Keluar'));
      await waitFor(tester, 'Masuk dengan Google');
      expect(auth.currentUid, isNull);
      expect(find.text('Akun terhubung'), findsNothing);
      subject = 'synthetic-android-b';
      await tester.tap(find.text('Masuk dengan Google'));
      await waitFor(tester, 'Akun terhubung');
      expect(auth.currentUid, isNot(firstUid));
      expect((await profiles.load()).onboardingComplete, isFalse);
      await tester.tap(find.text('Keluar'));
      await waitFor(tester, 'Masuk dengan Google');
      expect(auth.currentUid, isNull);
      await tester.pumpWidget(const SizedBox());
      expect(await store.read(), isNull);
      auth.close();
    },
  );
}
