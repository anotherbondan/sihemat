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
import 'planning_flow_test.dart' show waitText, tapText, fill;

Future<void> visibleText(WidgetTester t, String text) async {
  await t.pump(const Duration(seconds: 1));
  final target = find.text(text);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 60,
    );
  }
  await waitText(t, text);
}

Future<void> openSettings(WidgetTester t) async {
  await visibleText(t, 'Ringkasan dan pengaturan');
  final tile = find.text('Ringkasan dan pengaturan');
  await t.ensureVisible(tile);
  await t.pump(const Duration(milliseconds: 300));
  if (find.text('Ringkasan dari backend').evaluate().isEmpty) {
    await tapText(t, 'Ringkasan dan pengaturan');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'fake text -> correction -> review -> confirm; fresh backend insight; delete history; two accounts',
    (t) async {
      const store = SecureSessionStore('hebat.auth.m3.synthetic-test');
      await store.clear();
      final run = DateTime.now().microsecondsSinceEpoch;
      var subject = 'synthetic-assistant-a-$run';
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
      final base = Uri.parse('http://10.0.2.2:8003');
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
          profiles: HttpProfileRepository(
            baseUrl: base,
            auth: auth,
            client: http.Client(),
          ),
          ledger: repo,
        ),
      );
      await waitText(t, 'Masuk dengan Google');
      await tapText(t, 'Masuk dengan Google');
      await waitText(t, 'Saldo awal');
      await fill(t, 'Nominal IDR (contoh 25000.00)', '1000000.00');
      await fill(
        t,
        'Waktu efektif ISO 8601 dengan offset',
        '2026-01-01T00:00:00Z',
      );
      await tapText(t, 'Tinjau');
      await tapText(t, 'Konfirmasi simpan');
      await waitText(t, 'Rp1.000.000,00');
      await tapText(t, 'Asisten');
      await waitText(t, 'Percakapan baru');
      await fill(t, 'Judul percakapan baru (opsional)', 'Asisten sintetis M3');
      await tapText(t, 'Percakapan baru');
      await visibleText(t, 'Kirim teks untuk draft');
      await fill(
        t,
        'Teks transaksi',
        'Hari ini terima 500 ribu dari freelance.',
      );
      await tapText(t, 'Kirim teks untuk draft');
      await visibleText(t, 'Koreksi dan review draft');
      expect((await repo.read('transactions'))['items'], isEmpty);
      expect((await repo.read('onboarding'))['financial_revision'], 1);
      await tapText(t, 'Koreksi dan review draft');
      await fill(t, 'Nominal draft IDR (500000.00)', '450000.00');
      await fill(t, 'Kategori draft opsional', 'Proyek');
      final classification = find.byType(DropdownButton<String>).last;
      await t.ensureVisible(classification);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(classification);
      await t.pumpAndSettle();
      await t.tap(find.text('Tidak ditentukan').last);
      await t.pumpAndSettle();
      await tapText(t, 'Tinjau koreksi draft');
      await visibleText(t, 'Konfirmasi transaksi');
      expect((await repo.read('transactions'))['items'], isEmpty);
      await tapText(t, 'Konfirmasi transaksi');
      await t.pump(const Duration(seconds: 1));
      final transactions = ((await repo.read('transactions'))['items'] as List);
      expect(transactions.length, 1);
      final tx = transactions.single as Map<String, dynamic>;
      expect(tx['amount'], '450000.00');
      final metadata = await repo.read('transactions/${tx['id']}/details');
      expect(metadata['essentiality'], 'unspecified');
      expect(metadata['income_source'], 'freelance');
      await openSettings(t);
      await tapText(t, 'Ringkasan dari backend');
      await visibleText(t, 'Saldo tercatat: Rp1.450.000,00');
      // A newer confirmed edit must override all older chat snapshots.
      await repo.save(
        LedgerOperation('PATCH', 'transactions/${tx['id']}', {
          'expected_revision': 2,
          'amount': '400000.00',
          'kind': 'income',
          'occurred_at': tx['occurred_at'],
          'category': 'Proyek',
          'note': tx['note'],
        }),
      );
      await tapText(t, 'Muat ulang asisten');
      await visibleText(t, 'Ringkasan lama. Hitung ulang untuk data terbaru.');
      await openSettings(t);
      await tapText(t, 'Ringkasan dari backend');
      await visibleText(t, 'Saldo tercatat: Rp1.400.000,00');
      await fill(t, 'Teks transaksi', 'Transfer 150rb hari ini.');
      await tapText(t, 'Kirim teks untuk draft');
      await visibleText(t, 'Koreksi dan review draft');
      await tapText(t, 'Koreksi dan review draft');
      final direction = find.byType(DropdownButton<String>).first;
      await t.ensureVisible(direction);
      expect(t.widget<DropdownButton<String>>(direction).value, isNull);
      await tapText(t, 'Batal koreksi draft');
      await openSettings(t);
      await tapText(t, 'Hapus percakapan');
      expect(
        ((await repo.read('conversations'))['conversations'] as List).length,
        1,
      );
      await tapText(t, 'Konfirmasi hapus percakapan');
      await t.pump(const Duration(seconds: 1));
      expect((await repo.read('conversations'))['conversations'], isEmpty);
      expect((await repo.read('transaction-drafts'))['drafts'], isEmpty);
      expect(
        ((await repo.read('transactions'))['items'] as List).single['amount'],
        '400000.00',
      );
      expect((await repo.read('onboarding'))['financial_revision'], 3);
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      subject = 'synthetic-assistant-b-$run';
      await tapText(t, 'Masuk dengan Google');
      await waitText(t, 'Saldo awal');
      expect((await repo.read('conversations'))['conversations'], isEmpty);
      expect((await repo.read('transaction-drafts'))['drafts'], isEmpty);
      expect((await repo.read('transactions'))['items'], isEmpty);
      expect(find.text('Asisten sintetis M3'), findsNothing);
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      await store.clear();
    },
  );
}
