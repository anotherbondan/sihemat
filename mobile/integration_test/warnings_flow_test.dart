import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/warnings/push_permission.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'planning_flow_test.dart' show waitText, tapText;

Future<void> waitPermission(WidgetTester t, String value) async {
  final gateway = NativePushPermission();
  for (var i = 0; i < 80; i++) {
    if ((await gateway.read()).permission == value) return;
    await t.pump(const Duration(milliseconds: 500));
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('Native permission did not become $value');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native permission, push off warnings, preference confirmation and two-account logout',
    (t) async {
      const store = SecureSessionStore('hebat.auth.m5.synthetic-test');
      await store.clear();
      final run = DateTime.now().microsecondsSinceEpoch;
      var subject = 'synthetic-warnings-a-$run';
      final auth = FirebaseAuthRepository(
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
      final base = Uri.parse('http://10.0.2.2:8005');
      final repo = HttpLedgerRepository(
        baseUrl: base,
        auth: auth,
        client: http.Client(),
      );
      await t.pumpWidget(
        HebatApp(
          repository: HttpHealthRepository(
            baseUrl: base,
            client: http.Client(),
          ),
          auth: auth,
          ledger: repo,
          profiles: HttpProfileRepository(
            baseUrl: base,
            auth: auth,
            client: http.Client(),
          ),
          pushPermissions: NativePushPermission(),
        ),
      );
      await waitText(t, 'Masuk dengan Google');
      await tapText(t, 'Masuk dengan Google');
      await waitText(t, 'Saldo awal');
      // Explicit synthetic setup; UI financial confirmation was verified in M2.
      await repo.save(
        LedgerOperation('PUT', 'onboarding', {
          'expected_revision': 0,
          'opening_balance': '50.00',
          'safe_balance': '100.00',
          'opening_at': '2026-01-01T00:00:00Z',
        }),
      );
      await tapText(t, 'Muat ulang');
      await waitText(t, 'Saldo tercatat: Rp50,00');
      await tapText(t, 'Peringatan');
      await waitText(t, 'Saldo tercatat di bawah batas aman');
      expect((await repo.read('warnings'))['items'], hasLength(1));
      await t.ensureVisible(find.text('Tinjau preferensi'));
      await tapText(t, 'Tinjau preferensi');
      await tapText(t, 'Konfirmasi preferensi');
      expect((await repo.read('warning-preferences'))['push_enabled'], false);
      // Host harness changes only this synthetic emulator package's permission.
      debugPrint('M5_READY_FOR_GRANT');
      await waitPermission(t, 'permitted');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(seconds: 1));
      await waitText(t, 'Izin perangkat: diizinkan');
      expect((await repo.read('warnings'))['items'], hasLength(1));
      await tapText(t, 'Kembali ke beranda');
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      subject = 'synthetic-warnings-b-$run';
      await tapText(t, 'Masuk dengan Google');
      await waitText(t, 'Saldo awal');
      expect((await repo.read('warnings'))['items'], isEmpty);
      expect((await repo.read('warning-preferences'))['confirmed'], false);
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      await t.pumpWidget(const SizedBox());
    },
  );
}
