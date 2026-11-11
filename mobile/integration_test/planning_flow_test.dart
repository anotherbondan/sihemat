import 'package:hebat/ui/text_field.dart';
import 'package:hebat/ui/calendar_field.dart';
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
import 'support/effective_time_fixture.dart';

Future<void> waitText(WidgetTester t, String text) async {
  for (var i = 0; i < 100 && find.text(text).evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
  expect(find.text(text), findsWidgets);
}

Future<void> tapText(WidgetTester t, String text) async {
  if (text == 'Keluar' && find.text(text).evaluate().isEmpty) {
    await tapText(t, 'Profil akun');
  }
  final projectionTab = find.byKey(const Key('planning-projection-tab'));
  final target = text == 'Proyeksi' && projectionTab.evaluate().isNotEmpty
      ? projectionTab
      : find.text(text).evaluate().isNotEmpty
      ? find.text(text)
      : find.byTooltip(text);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  final f = target.last;
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> fill(WidgetTester t, String label, String value) async {
  if (label == 'Waktu efektif ISO 8601 dengan offset') {
    await seedTransactionTime(t, value);
    return;
  }
  final calendar = find.byWidgetPredicate(
    (w) => w is CalendarField && w.label == label.replaceAll(' YYYY-MM-DD', ''),
  );
  if (calendar.evaluate().isNotEmpty) {
    await t.ensureVisible(calendar);
    await t.tap(
      find.descendant(of: calendar, matching: find.byType(TextButton)).first,
    );
    await t.pumpAndSettle();
    t
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(DateTime.parse(value));
    await t.tap(find.text('Pilih'));
    await t.pumpAndSettle();
    return;
  }
  final actualLabel =
      label == 'Nominal IDR (contoh 25000.00)' &&
          find.byKey(const Key('transaction-amount')).evaluate().isNotEmpty
      ? 'Nominal'
      : label;
  final f = label == 'Teks transaksi'
      ? find.byKey(const Key('assistant-message-input'))
      : find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is UiTextField && w.decoration.labelText == actualLabel,
          ),
          matching: find.byType(TextField),
        );
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(f);
  await t.enterText(f, value);
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> select(WidgetTester t, String label) async {
  await t.tap(find.text(label).last);
  await t.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'schedule -> projection -> explicit partial realization -> read-only simulation -> second owner',
    (t) async {
      const store = SecureSessionStore('hebat.auth.m4.synthetic-test');
      await store.clear();
      final run = DateTime.now().microsecondsSinceEpoch;
      var subject = 'synthetic-planning-a-$run';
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
      final base = Uri.parse('http://10.0.2.2:8002');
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
      await fill(t, 'Saldo awal', '2000000.00');
      await seedEffectiveTime(t, '2026-01-01T00:00:00Z');
      await fill(t, 'Batas aman opsional', '1000000.00');
      await tapText(t, 'Tinjau');
      await tapText(t, 'Konfirmasi simpan');
      await waitText(t, 'Rp2.000.000,00');
      final today = DateTime.parse(
        (await repo.read('dashboard'))['as_of'] as String,
      ).toUtc().add(const Duration(hours: 7));
      final tomorrow = today
          .add(const Duration(days: 1))
          .toIso8601String()
          .substring(0, 10);
      final through = today
          .add(const Duration(days: 366))
          .toIso8601String()
          .substring(0, 10);
      await tapText(t, 'Proyeksi');
      await tapText(t, 'Jadwal');
      await waitText(t, 'Tambah jadwal');
      await tapText(t, 'Tambah jadwal');
      await fill(t, 'Nominal estimasi IDR (600000.00)', '600000.00');
      await fill(t, 'Tanggal pertama YYYY-MM-DD', tomorrow);
      await fill(t, 'Sumber / uraian', 'Sewa sintetis M4');
      await tapText(t, 'Tinjau jadwal');
      expect((await repo.read('schedules'))['items'], isEmpty);
      await tapText(t, 'Konfirmasi simpan jadwal');
      await waitText(t, 'Tambah jadwal');
      expect(((await repo.read('schedules'))['items'] as List).length, 1);
      Future<void> coverage(bool income) async {
        await tapText(t, 'Konfirmasi kelengkapan');
        if (!income) {
          await t.tap(find.byType(DropdownButton<String>).first);
          await t.pumpAndSettle();
          await select(t, 'Pengeluaran');
        }
        await fill(t, 'Cakupan sampai YYYY-MM-DD', through);
        if (income) {
          await tapText(t, 'Tidak ada jadwal yang diketahui dalam cakupan');
        }
        await tapText(t, 'Tinjau jadwal');
        await tapText(t, 'Konfirmasi simpan jadwal');
        await waitText(t, 'Tambah jadwal');
      }

      await coverage(true);
      await coverage(false);
      await tapText(t, 'Proyeksi');
      await t.ensureVisible(find.byType(DropdownButton<String>).first);
      await t.tap(find.byType(DropdownButton<String>).first);
      await t.pumpAndSettle();
      await select(t, '3 bulan');
      await tapText(t, 'Hitung proyeksi');
      await tapText(t, 'Dasar perhitungan');
      await waitText(t, 'Rp200.000');
      await tapText(t, 'Kembali ke beranda');
      await waitText(t, 'Tambah transaksi');
      await tapText(t, 'Tambah transaksi');
      await fill(t, 'Nominal IDR (contoh 25000.00)', '150000.00');
      await fill(
        t,
        'Waktu efektif ISO 8601 dengan offset',
        '2026-01-02T00:00:00Z',
      );
      await tapText(t, 'Hubungkan ke jadwal (opsional)');
      await tapText(t, 'Pilih occurrence untuk realisasi');
      await waitText(t, 'Pilih occurrence');
      final dd = find.byType(DropdownButton<String>).last;
      await t.ensureVisible(dd);
      await t.pump(const Duration(milliseconds: 200));
      await t.tap(dd);
      await t.pumpAndSettle();
      await select(t, '$tomorrow / Sewa sintetis M4 / sisa 600000.00');
      await fill(t, 'Nominal realisasi IDR (100000.00)', '100000.00');
      await tapText(t, 'Tambahkan realisasi ke review');
      await tapText(t, 'Tinjau');
      await tapText(t, 'Konfirmasi simpan');
      await waitText(t, 'Rp1.850.000,00');
      final txid =
          ((await repo.read('transactions'))['items'] as List).single['id'];
      expect(
        ((await repo.read('transactions/$txid/allocations'))['allocations']
                as List)
            .single['amount'],
        '100000.00',
      );
      await tapText(t, 'Proyeksi');
      await waitText(t, 'Hitung proyeksi');
      await t.tap(find.byType(DropdownButton<String>).first);
      await t.pumpAndSettle();
      await select(t, '3 bulan');
      await tapText(t, 'Hitung proyeksi');
      await tapText(t, 'Dasar perhitungan');
      await waitText(t, 'Rp150.000');
      final revision = (await repo.read('onboarding'))['financial_revision'];
      await tapText(t, 'Coba simulasi pembelian');
      await fill(t, 'Pembelian sekali', '500000.00');
      await fill(t, 'Tanggal pembelian YYYY-MM-DD', tomorrow);
      await tapText(t, 'Coba simulasi');
      await t.pump(const Duration(seconds: 1));
      await t.scrollUntilVisible(
        find.text('Selisih saldo akhir: -Rp500.000,00'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await waitText(t, 'Selisih saldo akhir: -Rp500.000,00');
      expect((await repo.read('onboarding'))['financial_revision'], revision);
      await fill(t, 'Pembelian sekali', '');
      final monthly = find.byType(DropdownButton<String>).last;
      await t.ensureVisible(monthly);
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(monthly);
      await t.pumpAndSettle();
      await select(t, 'Sewa sintetis M4');
      await fill(t, 'Pengurangan per bulan', '200000.00');
      await tapText(t, 'Coba simulasi');
      await t.pump(const Duration(seconds: 1));
      await t.scrollUntilVisible(
        find.text('Selisih saldo akhir: Rp600.000,00'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await waitText(t, 'Selisih saldo akhir: Rp600.000,00');
      expect((await repo.read('onboarding'))['financial_revision'], revision);
      await tapText(t, 'Buka edit jadwal untuk review terpisah');
      final proposed = find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w is UiTextField &&
              w.decoration.labelText == 'Nominal estimasi IDR (600000.00)',
        ),
        matching: find.byType(TextField),
      );
      await t.ensureVisible(proposed);
      expect(t.widget<TextField>(proposed).controller!.text, '400000.00');
      expect((await repo.read('onboarding'))['financial_revision'], revision);
      await tapText(t, 'Batal');
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      subject = 'synthetic-planning-b-$run';
      await tapText(t, 'Masuk dengan Google');
      await waitText(t, 'Saldo awal');
      expect((await repo.read('schedules'))['items'], isEmpty);
      expect((await repo.read('transactions'))['items'], isEmpty);
      expect((await repo.read('planning-status'))['items'], isEmpty);
      expect(find.text('Skenario sementara'), findsNothing);
      await tapText(t, 'Keluar');
      await waitText(t, 'Masuk dengan Google');
      await store.clear();
    },
  );
}
