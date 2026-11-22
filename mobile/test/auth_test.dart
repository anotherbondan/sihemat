import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/auth_fakes.dart';

final profileBody = jsonEncode(
  (jsonDecode(
        File('../contracts/examples/profile-v0.1.json').readAsStringSync(),
      )
      as Map)['profile'],
);

void main() {
  test(
    'profile refreshes token once on 401; owner is never sent as a selector',
    () async {
      final auth = TestAuth(uid: 'synthetic-a');
      addTearDown(auth.dispose);
      var calls = 0;
      final profiles = HttpProfileRepository(
        baseUrl: Uri.parse('http://localhost'),
        auth: auth,
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/profile');
          expect(request.url.query, isEmpty);
          expect(request.followRedirects, isFalse);
          expect(request.body, isEmpty);
          expect(
            request.headers['Authorization'],
            'Bearer ${calls == 0 ? 'initial' : 'fresh'}-synthetic-a',
          );
          return http.Response(
            calls++ == 0 ? '{}' : profileBody,
            calls == 1 ? 401 : 200,
          );
        }),
      );
      expect((await profiles.load()).timezone, 'Asia/Jakarta');
      expect(auth.refreshes, [false, true]);
      expect(calls, 2);
      profiles.close();
    },
  );

  test(
    'persistent 401, forbidden, outage and malformed responses cannot show a profile',
    () async {
      for (final status in [401, 403, 503, 200]) {
        final auth = TestAuth(uid: 'synthetic-a');
        addTearDown(auth.dispose);
        var calls = 0;
        final profiles = HttpProfileRepository(
          baseUrl: Uri.parse('http://localhost'),
          auth: auth,
          client: MockClient((_) async {
            calls++;
            return http.Response('{}', status);
          }),
        );
        await expectLater(
          profiles.load(),
          throwsA(switch (status) {
            401 => AuthFailure.unauthenticated,
            403 => AuthFailure.forbidden,
            503 => AuthFailure.unavailable,
            _ => AuthFailure.invalid,
          }),
        );
        expect(calls, status == 401 ? 2 : 1);
        profiles.close();
      }
    },
  );

  test(
    'a late response for account A is discarded after switching to B',
    () async {
      final auth = TestAuth(uid: 'synthetic-a');
      addTearDown(auth.dispose);
      final response = Completer<http.Response>();
      final started = Completer<void>();
      final profiles = HttpProfileRepository(
        baseUrl: Uri.parse('http://localhost'),
        auth: auth,
        client: MockClient((_) {
          started.complete();
          return response.future;
        }),
      );
      final pending = profiles.load();
      await started.future;
      auth.switchTo('synthetic-b');
      response.complete(http.Response(profileBody, 200));
      await expectLater(pending, throwsA(AuthFailure.changed));
      profiles.close();
    },
  );

  test('authentication config never silently enables emulation', () {
    const disabled = AuthConfig(mode: 'disabled', projectId: '', apiKey: '');
    disabled.validate(release: true);
    const emulator = AuthConfig(
      mode: 'emulator',
      projectId: 'demo-hebat',
      apiKey: 'synthetic-public-config',
    );
    emulator.validate(release: false);
    expect(() => emulator.validate(release: true), throwsFormatException);
    expect(
      () => const AuthConfig(
        mode: 'firebase',
        projectId: '',
        apiKey: '',
      ).validate(release: false),
      throwsFormatException,
    );
  });

  testWidgets(
    'SIHEMAT appears in the app title and fits on a narrow sign-in screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final auth = TestAuth();
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
        'SIHEMAT',
      );
      final name = find.text('SIHEMAT').hitTestable();
      expect(name, findsOneWidget);
      expect(tester.getRect(name).right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Google cancellation returns to login without failure or fake success',
    (tester) async {
      final auth = TestAuth()..signInError = AuthFailure.cancelled;
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Masuk dengan Google'));
      await tester.pumpAndSettle();
      expect(auth.signInCalls, 1);
      expect(find.text('Kenali arus kasmu'), findsOneWidget);
      expect(find.text('Akun terhubung'), findsNothing);
      expect(find.textContaining('Login belum berhasil'), findsNothing);
    },
  );

  testWidgets(
    'missing config disables login; public health remains accessible',
    (tester) async {
      final auth = TestAuth(canSignIn: false);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Masuk dengan Google'));
      expect(auth.signInCalls, 0);
      await tester.tap(find.text('Periksa koneksi'));
      await tester.pumpAndSettle();
      expect(find.text('Backend siap digunakan'), findsOneWidget);
    },
  );

  testWidgets(
    'restored session loads profile; signout hides data even on failure',
    (tester) async {
      final auth = TestAuth(uid: 'synthetic-a');
      addTearDown(auth.dispose);
      final profiles = TestProfiles(auth);
      await tester.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: profiles,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Zona waktu: UTC'), findsOneWidget);
      auth.signOutError = AuthFailure.unavailable;
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('Zona waktu: UTC'), findsNothing);
      expect(find.text('Keluar belum selesai. Coba lagi.'), findsOneWidget);
      auth.signOutError = null;
      await tester.tap(find.text('Coba keluar lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Kenali arus kasmu'), findsOneWidget);
    },
  );

  testWidgets('switching accounts never renders a pending old-owner profile', (
    tester,
  ) async {
    final auth = TestAuth(uid: 'synthetic-a');
    addTearDown(auth.dispose);
    final profiles = TestProfiles(auth);
    final old = Completer<AccountProfile>();
    profiles.pending['synthetic-a'] = old;
    await tester.pumpWidget(
      HebatApp(
        repository: MockHealthRepository(),
        auth: auth,
        profiles: profiles,
      ),
    );
    await tester.pump();
    await tester.pump();
    auth.switchTo('synthetic-b');
    await tester.pumpAndSettle();
    expect(find.text('Zona waktu: Asia/Jakarta'), findsOneWidget);
    old.complete(
      const AccountProfile(
        timezone: 'UTC',
        financialRevision: 0,
        onboardingComplete: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Zona waktu: UTC'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
