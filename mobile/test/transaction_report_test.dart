import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/design/transaction_report_fixture.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/ledger/transaction_report_screen.dart';
import 'package:hebat/features/ledger/monthly_transactions_view.dart';
import 'package:hebat/ui/theme.dart';

class ReportFake extends DesignLedgerRepository {
  final reads = <String>[];
  bool fail = false;
  int reportRevision = 7;
  Completer<Map<String, dynamic>>? pending;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    reads.add(path);
    if (!path.startsWith('transaction-report')) return super.read(path);
    if (fail) throw LedgerFailure.unavailable;
    if (pending != null) return pending!.future;
    final out =
        jsonDecode(jsonEncode(transactionReportFixture))
            as Map<String, dynamic>;
    final month = Uri.parse(path).queryParameters['month'];
    if (month != null) out['summary']['period_start'] = month;
    out['summary']['financial_revision'] = reportRevision;
    return out;
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) =>
      throw StateError('Reports must never write');
}

Widget host(Widget child) => MaterialApp(
  theme: hebatMaterialTheme,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('report opens inside Transactions and back returns to the list', (
    t,
  ) async {
    final repo = ReportFake();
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
    expect(find.text('Arus kas tercatat'), findsOneWidget);
    expect(find.byKey(const Key('monthly-net-cashflow')), findsOneWidget);
    await t.ensureVisible(find.text('Laporan transaksi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Laporan transaksi'));
    await t.pumpAndSettle();
    expect(find.text('Tambah transaksi'), findsNothing);
    expect(find.text('Selisih +Rp1.525.000'), findsOneWidget);
    expect(find.text('Surplus arus kas'), findsOneWidget);
    expect(find.text('Contoh data'), findsNothing);
    expect(
      t.widget<Text>(find.byKey(const Key('report-closing-balance'))).data,
      'Rp5.075.000',
    );
    await t.scrollUntilVisible(
      find.byType(ReportCashflowChart),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ReportCashflowChart), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byType(TransactionReportScreen), findsNothing);
    expect(find.text('Catat transaksi'), findsOneWidget);
    expect(find.byType(MonthlyTransactionsView), findsOneWidget);
  });

  testWidgets(
    'month changes fetch fresh server data, error hides old totals and retry recovers',
    (t) async {
      final repo = ReportFake();
      await t.pumpWidget(host(TransactionReportScreen(repository: repo)));
      await t.pumpAndSettle();
      expect(
        t
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Sudah bulan terbaru',
              ),
            )
            .onPressed,
        isNull,
      );
      repo.fail = true;
      await t.tap(find.byTooltip('Bulan sebelumnya'));
      await t.pumpAndSettle();
      expect(repo.reads.last, 'transaction-report?month=2026-09-01');
      expect(find.byKey(const Key('report-closing-balance')), findsNothing);
      expect(
        find.text('Laporan belum tersedia. Coba muat ulang.'),
        findsOneWidget,
      );
      repo.fail = false;
      await t.tap(find.text('Coba lagi'));
      await t.pumpAndSettle();
      expect(find.byType(ReportCashflowChart), findsOneWidget);
    },
  );

  testWidgets(
    'small phone with large text retains all report content without overflow',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        host(TransactionReportScreen(repository: ReportFake())),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Muat ulang laporan'),
        250,
        scrollable: find.byType(Scrollable).first,
      );

      expect(t.takeException(), isNull);
    },
  );

  testWidgets('late owner response cannot reappear after report is disposed', (
    t,
  ) async {
    final repo = ReportFake()..pending = Completer();
    await t.pumpWidget(host(TransactionReportScreen(repository: repo)));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    repo.pending!.complete(transactionReportFixture);
    await t.pumpAndSettle();
    expect(find.byType(TransactionReportScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  test(
    'report money hides only zero fractions and expense text meets contrast',
    () {
      expect(reportMoney('1234.00'), 'Rp1.234');
      expect(reportMoney('-1234.01'), '-Rp1.234,01');
      expect(
        (Colors.white.computeLuminance() + 0.05) /
            (reportExpenseText.computeLuminance() + 0.05),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets(
    'chart shares a scale, uses slim bars and marks the selected month',
    (t) async {
      await t.pumpWidget(
        host(
          ReportCashflowChart(
            months: const [
              {'month': '2026-09-01', 'income': '100.00', 'expense': '50.00'},
              {'month': '2026-10-01', 'income': '200.00', 'expense': '150.00'},
            ],
            selectedMonth: '2026-10-01',
            onSelected: (_) {},
          ),
        ),
      );
      final short = t.getSize(
        find.byKey(const ValueKey('report-bar-2026-09-01-income')),
      );
      final tall = t.getSize(
        find.byKey(const ValueKey('report-bar-2026-10-01-income')),
      );
      expect(short.height * 2, tall.height);
      expect(tall.width, 9);
      final selected =
          t
                  .widget<Container>(
                    find.byKey(const ValueKey('report-column-2026-10-01')),
                  )
                  .decoration
              as BoxDecoration;
      final other =
          t
                  .widget<Container>(
                    find.byKey(const ValueKey('report-column-2026-09-01')),
                  )
                  .decoration
              as BoxDecoration;
      expect(selected.border, isNotNull);
      expect(other.border, isNull);
      expect(find.text('Skala tiap sisi: Rp0 – Rp200'), findsOneWidget);
    },
  );

  testWidgets('preview is marked as an example and balance info opens on tap', (
    t,
  ) async {
    await t.pumpWidget(
      host(TransactionReportScreen(repository: DesignLedgerRepository())),
    );
    await t.pumpAndSettle();
    expect(find.text('Contoh data'), findsOneWidget);
    final next = find.byWidgetPredicate(
      (w) => w is IconButton && w.tooltip == 'Sudah bulan terbaru',
    );
    expect(t.getSize(next).width, greaterThanOrEqualTo(44));
    expect(t.getSize(next).height, greaterThanOrEqualTo(44));
    await t.tap(find.byTooltip('Tentang saldo akhir'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Tidak termasuk rencana mendatang'),
      findsOneWidget,
    );
  });
}
