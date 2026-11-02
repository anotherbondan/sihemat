import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

Future<void> waitText(WidgetTester tester, String text) async {
  for (var i = 0; i < 100 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(find.text(text), findsOneWidget);
}

Future<void> tapText(WidgetTester tester, String text) async {
  if (text == 'Keluar' && find.text(text).evaluate().isEmpty) {
    await tapText(tester, 'Profil akun');
  }
  final target = find.text(text).evaluate().isNotEmpty
      ? find.text(text).first
      : find.byTooltip(text);
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'confirmed ledger through Firebase emulator, API and PostgreSQL; two owners',
    (tester) async {
      const store = SecureSessionStore('hebat.auth.m2.synthetic-test');
      await store.clear();
      final run = DateTime.now().microsecondsSinceEpoch;
      var subject = 'synthetic-ledger-a-$run';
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
      final base = Uri.parse('http://10.0.2.2:8001');
      final ledger = HttpLedgerRepository(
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
          profiles: HttpProfileRepository(
            baseUrl: base,
            auth: auth,
            client: http.Client(),
          ),
          ledger: ledger,
        ),
      );
      await waitText(tester, 'Masuk dengan Google');
      await tapText(tester, 'Masuk dengan Google');
      await waitText(tester, 'Saldo awal');
      Future<void> amount(String value) async {
        await tester.enterText(find.byType(TextField).first, value);
      }

      await amount('1000000.00');
      await tester.enterText(
        find.byType(TextField).at(1),
        '2026-01-01T00:00:00Z',
      );
      await tapText(tester, 'Tinjau');
      await tapText(tester, 'Konfirmasi simpan');
      await waitText(tester, 'Rp1.000.000,00');
      final uidA = auth.currentUid;
      Future<void> create(String value, String stamp, bool income) async {
        await tapText(tester, 'Tambah transaksi');
        await amount(value);
        await tapText(tester, 'Masukkan waktu secara manual');
        await tester.enterText(
          find.byKey(const Key('transaction-timestamp')),
          stamp,
        );
        if (income) {
          await tester.ensureVisible(find.byType(DropdownButton<String>));
          await tester.tap(find.byType(DropdownButton<String>));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Pemasukan').last);
          await tester.pumpAndSettle();
        }
        await tapText(tester, 'Tinjau');
        await tapText(tester, 'Konfirmasi simpan');
      }

      await create('500000.00', '2026-01-02T00:00:00Z', true);
      await waitText(tester, 'Rp1.500.000,00');
      await create('25000.00', '2026-01-03T00:00:00Z', false);
      await waitText(tester, 'Rp1.475.000,00');
      await tapText(tester, 'Transaksi');
      await tester.tap(find.byTooltip('Tindakan transaksi').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Edit');
      await amount('50000.00');
      await tapText(tester, 'Tinjau');
      await tapText(tester, 'Konfirmasi simpan');
      await waitText(tester, 'Rp50.000,00');
      await tester.tap(find.byTooltip('Tindakan transaksi').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Hapus');
      await tapText(tester, 'Batal hapus');
      expect((await ledger.read('onboarding'))['financial_revision'], 4);
      await tester.tap(find.byTooltip('Tindakan transaksi').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Hapus');
      await tapText(tester, 'Konfirmasi hapus');
      await waitText(tester, 'Rp500.000,00');
      await tapText(tester, 'Beranda');
      await waitText(tester, 'Rp1.500.000,00');
      await tapText(tester, 'Keluar');
      await waitText(tester, 'Masuk dengan Google');
      subject = 'synthetic-ledger-b-$run';
      await tapText(tester, 'Masuk dengan Google');
      await waitText(tester, 'Saldo awal');
      expect(auth.currentUid, isNot(uidA));
      expect(find.text('Rp1.500.000,00'), findsNothing);
      expect((await ledger.read('transactions'))['items'], isEmpty);
      await amount('0.00');
      await tester.enterText(
        find.byType(TextField).at(1),
        '2026-01-01T00:00:00Z',
      );
      await tapText(tester, 'Tinjau');
      await tapText(tester, 'Konfirmasi simpan');
      await waitText(tester, 'Rp0,00');
      await tapText(tester, 'Keluar');
      await waitText(tester, 'Masuk dengan Google');
      await tester.pumpWidget(const SizedBox());
      expect(await store.read(), isNull);
      auth.close();
    },
  );
}
