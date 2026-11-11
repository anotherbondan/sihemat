import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/design/transaction_report_fixture.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/ledger/monthly_transactions_view.dart';
import 'package:hebat/features/ledger/transaction_card.dart';
import 'package:hebat/ui/theme.dart';
import 'transaction_report_test.dart' show ReportFake;

Future<void> openMonthly(WidgetTester t, ReportFake repo) async {
  await t.pumpWidget(
    MaterialApp(
      theme: hebatMaterialTheme,
      home: LedgerScreen(repository: repo, logout: () async {}),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Transaksi'),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> press(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Transactions opens the selected monthly summary with server categories',
    (t) async {
      final repo = ReportFake();
      await openMonthly(t, repo);
      expect(find.byType(MonthlyTransactionsView), findsOneWidget);
      expect(find.text('Arus kas tercatat'), findsOneWidget);
      expect(find.text('+Rp1.525.000'), findsOneWidget);
      expect(find.text('Catat transaksi').hitTestable(), findsOneWidget);
      expect(find.text('Kebutuhan rutin'), findsNothing);
      await press(t, find.text('Rincian kategori pengeluaran'));
      expect(find.text('Kebutuhan rutin'), findsOneWidget);
      expect(find.text('Rp850.000'), findsOneWidget);
      expect(find.text('Rp125.000'), findsOneWidget);
      expect(repo.reads, contains('transaction-report'));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'period change hides old totals and keeps the requested month on reload',
    (t) async {
      final repo = ReportFake();
      await openMonthly(t, repo);
      repo.pending = Completer();
      await t.tap(find.byTooltip('Bulan sebelumnya'));
      await t.pump();
      expect(find.byKey(const Key('monthly-net-cashflow')), findsNothing);
      expect(repo.reads, contains('transaction-report?month=2026-09-01'));
      final next =
          jsonDecode(jsonEncode(transactionReportFixture))
              as Map<String, dynamic>;
      next['summary']['period_start'] = '2026-09-01';
      next['summary']['period_end'] = '2026-09-30';
      repo.pending!.complete(next);
      repo.pending = null;
      await t.pumpAndSettle();
      expect(find.text('Sep 2026'), findsOneWidget);
      await t.tap(find.byTooltip('Muat ulang'));
      await t.pumpAndSettle();
      expect(
        repo.reads.lastWhere((p) => p.startsWith('transaction-report')),
        'transaction-report?month=2026-09-01',
      );
    },
  );

  for (final stale in [false, true]) {
    testWidgets(
      '${stale ? 'mismatched revision' : 'report outage'} hides totals and leaves manual recording available',
      (t) async {
        final repo = ReportFake();
        await openMonthly(t, repo);
        if (stale) {
          repo.reportRevision = 8;
        } else {
          repo.fail = true;
        }
        await t.tap(find.byTooltip('Muat ulang'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('monthly-net-cashflow')), findsNothing);
        expect(find.textContaining('Ringkasan belum tersedia'), findsOneWidget);
        await press(t, find.text('Catat transaksi'));
        expect(find.text('Tambah transaksi'), findsOneWidget);
        expect(find.text('Konfirmasi simpan'), findsNothing);
      },
    );
  }

  testWidgets(
    'compact record details use existing review/edit flow and full-list back returns to monthly',
    (t) async {
      final repo = ReportFake();
      await openMonthly(t, repo);
      final record = find.byKey(
        const ValueKey(
          'transaction-header-00000000-0000-0000-0000-000000000012',
        ),
      );
      await press(t, record);
      expect(find.text('Jenis: Pengeluaran'), findsOneWidget);
      await press(t, find.text('Edit'));
      expect(find.text('Edit transaksi'), findsOneWidget);
      await press(t, find.text('Tinjau'));
      expect(find.text('Rp125.000'), findsOneWidget);
      expect(find.text('Konfirmasi simpan'), findsOneWidget);
      await press(t, find.text('Ubah detail'));
      await press(t, find.text('Batal'));
      await press(t, find.text('Hapus'));
      expect(find.text('Tinjau penghapusan'), findsOneWidget);
      expect(find.text('Konfirmasi hapus'), findsOneWidget);
      await press(t, find.text('Batal hapus'));
      await press(t, find.text('Semua transaksi'));
      expect(find.byType(MonthlyTransactionsView), findsNothing);
      expect(find.text('Tambah transaksi'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(MonthlyTransactionsView), findsOneWidget);
    },
  );

  testWidgets(
    'late monthly report cannot return after the account screen is disposed',
    (t) async {
      final repo = ReportFake()..pending = Completer();
      await openMonthly(t, repo);
      await t.pumpWidget(const SizedBox());
      repo.pending!.complete(transactionReportFixture);
      await t.pumpAndSettle();
      expect(find.byType(MonthlyTransactionsView), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'monthly exact negatives and long records reflow at 320px with large text',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final data =
          jsonDecode(jsonEncode(transactionReportFixture))
              as Map<String, dynamic>;
      data['net_cashflow'] = '-999999999999999999.99';
      data['summary']['categories'][1]['category'] = null;
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: MonthlyTransactionsView(
                  report: data,
                  selectMonth: (_) {},
                  allTransactions: () {},
                  fullReport: () {},
                  transaction: (item) => TransactionCard(
                    item: item,
                    timezone: 'Asia/Jakarta',
                    expanded: false,
                    loading: false,
                    compact: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('-Rp999.999.999.999.999.999,99'), findsOneWidget);
      await press(t, find.text('Rincian kategori pengeluaran'));
      expect(find.text('Tanpa kategori'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Laporan transaksi'), 200);
      expect(t.takeException(), isNull);
    },
  );
}
