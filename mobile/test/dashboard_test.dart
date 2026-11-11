import 'package:hebat/ui/panels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/display_time.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';

class DashboardRepo implements LedgerRepository {
  final operations = <LedgerOperation>[];
  final reads = <String>[];
  List<Map<String, dynamic>> transactions = [];
  int detailsRevision = 3;
  String balance = '1475000.00';
  bool dateOnlyPeriod = false;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    reads.add(path);
    if (path.endsWith('/allocations')) {
      return {'financial_revision': detailsRevision, 'allocations': []};
    }
    if (path.endsWith('/details')) {
      return {
        'financial_revision': detailsRevision,
        'income_source': null,
        'essentiality': 'flexible',
      };
    }
    if (path == 'transactions') {
      return {
        'financial_revision': 3,
        'items': transactions,
        'next_cursor': null,
      };
    }
    return switch (path) {
      'onboarding' => {
        'opening_at': '2026-01-01T00:00:00Z',
        'opening_balance': '1000000.00',
        'financial_revision': 3,
        'timezone': 'Asia/Jakarta',
        'missing_setup_fields': [
          'safe_balance',
          'income_schedules',
          'warning_preferences',
        ],
      },
      'dashboard' => {
        'financial_revision': 3,
        'recorded_balance': balance,
        'income': '500000.00',
        'expense': '25000.00',
        'period_opening_balance': '1000000.00',
        'period_closing_balance': '1475000.00',
        'as_of': '2026-01-04T00:00:00Z',
        'period_start': dateOnlyPeriod ? '2026-01-01' : '2026-01-01T00:00:00Z',
        'period_end': dateOnlyPeriod ? '2026-01-04' : '2026-01-04T00:00:00Z',
        'safe_balance': null,
        'current_below_safe': null,
        'partial_coverage': true,
        'coverage_start': '2026-01-01T00:00:00Z',
        'categories': [
          {'category': null, 'income': '500000.00', 'expense': '25000.00'},
        ],
      },
      _ => {'financial_revision': 3, 'items': [], 'next_cursor': null},
    };
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    operations.add(operation);
    throw LedgerFailure.unavailable;
  }

  @override
  void close() {}
}

Future<void> show(
  WidgetTester t,
  DashboardRepo repo, {
  Future<void> Function()? logout,
}) async {
  await t.pumpWidget(
    MaterialApp(
      home: LedgerScreen(repository: repo, logout: logout ?? () async {}),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      180,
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
    'backend calendar period dates remain readable after UI migration',
    (t) async {
      final repo = DashboardRepo()..dateOnlyPeriod = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('1 Jan 2026 hingga 4 Jan 2026 (WIB)'), findsOneWidget);
      expect(find.textContaining('Belum tersedia hingga'), findsNothing);
      expect(repo.operations, isEmpty);
    },
  );
  test(
    'account timezone conversion handles date rollover and explicit UTC fallback',
    () {
      expect(
        formatLedgerTime('2026-01-31T18:30:00Z', 'Asia/Jakarta', time: true),
        '1 Feb 2026, 01.30 WIB',
      );
      expect(
        formatLedgerTime(
          '2026-02-01T01:30:00+07:00',
          'Asia/Makassar',
          time: true,
        ),
        '1 Feb 2026, 02.30 WITA',
      );
      expect(
        formatLedgerTime('2026-01-31T18:30:00Z', 'Europe/Paris', time: true),
        '31 Jan 2026, 18.30 UTC',
      );
      expect(ledgerZoneSupported('Europe/Paris'), false);
      expect(formatLedgerTime(null, 'Asia/Jakarta'), 'Belum tersedia');
      expect(
        formatLedgerTime('2026-01-01T01:00:00', 'Asia/Jakarta'),
        'Belum tersedia',
      );
    },
  );

  testWidgets(
    'backend balance stays exact and negative; details and missing setup remain accessible',
    (t) async {
      final repo = DashboardRepo()..balance = '-123.45';
      await show(t, repo);
      expect(
        t.widget<Text>(find.byKey(const Key('recorded-balance'))).data,
        '-Rp123,45',
      );
      expect(find.text('Batas aman belum diatur'), findsOneWidget);
      expect(find.textContaining('Saldo tidak di bawah'), findsNothing);
      expect(find.text('Diperbarui 4 Jan 2026, 07.00 WIB'), findsOneWidget);
      expect(find.textContaining('income_schedules'), findsNothing);
      await tap(t, find.text('Rincian periode'));
      expect(find.text('Saldo akhir periode: Rp1.475.000,00'), findsOneWidget);
      expect(
        find.textContaining('Riwayat sebelumnya belum tercatat'),
        findsOneWidget,
      );
      await tap(t, find.text('Data arus kas belum lengkap'));
      expect(find.text('Jadwal pemasukan'), findsOneWidget);
      expect(repo.operations, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'bottom navigation and profile logout hide financial data on logout failure',
    (t) async {
      await show(
        t,
        DashboardRepo(),
        logout: () async => throw StateError('synthetic outage'),
      );
      await tap(
        t,
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Transaksi'),
        ),
      );
      await tap(t, find.text('Semua transaksi'));
      expect(find.text('Belum ada transaksi.'), findsOneWidget);
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      await tap(t, find.byTooltip('Profil akun'));
      expect(find.text('Akun terhubung'), findsOneWidget);
      await tap(t, find.text('Keluar'));
      expect(find.byKey(const Key('recorded-balance')), findsNothing);
      expect(find.text('Keluar belum selesai. Coba lagi.'), findsOneWidget);
      expect(find.text('Coba keluar lagi'), findsOneWidget);
    },
  );

  testWidgets(
    'uncertain confirmation keeps operation and hides navigation out of the editor',
    (t) async {
      final repo = DashboardRepo();
      await show(t, repo);
      await tap(t, find.text('Tambah transaksi'));
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byTooltip('Profil akun'), findsNothing);
      await t.enterText(find.byType(TextField).first, '12345.00');
      // The calendar default is offset-aware; typing alone never saves.
      await tap(t, find.text('Tinjau'));
      await tap(t, find.text('Konfirmasi simpan'));
      final operation = repo.operations.single;
      await tap(t, find.text('Konfirmasi simpan'));
      expect(repo.operations.last, same(operation));
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byTooltip('Profil akun'), findsNothing);
    },
  );

  testWidgets(
    '320-wide phone at double text scale scrolls without layout overflow',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await show(t, DashboardRepo());
      expect(t.takeException(), isNull);
      await tap(t, find.text('Tambah transaksi'));
      expect(find.text('Tambah transaksi'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );
  Map<String, dynamic> transaction(String id) => {
    'id': id,
    'kind': 'expense',
    'amount': '25000.00',
    'occurred_at': '2026-01-03T00:00:00Z',
    'category': 'Makan',
    'note': 'Makan siang dengan catatan yang cukup panjang untuk layar kecil',
  };
  Future<void> transactionsTab(WidgetTester t) async {
    await tap(
      t,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      ),
    );
    await tap(t, find.text('Semua transaksi'));
  }

  testWidgets(
    'details read only; delete menu needs confirmation and retry keeps identity',
    (t) async {
      final repo = DashboardRepo()..transactions = [transaction('one')];
      await show(t, repo);
      await transactionsTab(t);
      await tap(t, find.text('Lihat detail'));
      expect(find.text('Penandaan: Fleksibel'), findsOneWidget);
      expect(find.text('3 Jan 2026, 07.00 WIB'), findsOneWidget);
      expect(repo.operations, isEmpty);
      await tap(t, find.byTooltip('Tindakan transaksi'));
      await tap(t, find.text('Hapus'));
      expect(repo.reads.where((p) => p.endsWith('/details')).length, 2);
      expect(repo.operations, isEmpty);
      expect(find.text('Konfirmasi hapus'), findsOneWidget);
      await tap(t, find.text('Konfirmasi hapus'));
      final op = repo.operations.single;
      expect(op.method, 'DELETE');
      await tap(t, find.text('Konfirmasi hapus'));
      expect(repo.operations.last, same(op));
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets(
    'stale transaction metadata blocks editing and adding until reload',
    (t) async {
      final repo = DashboardRepo()
        ..transactions = [transaction('one')]
        ..detailsRevision = 4;
      await show(t, repo);
      await transactionsTab(t);
      await tap(t, find.byTooltip('Tindakan transaksi'));
      await tap(t, find.text('Edit'));
      expect(
        find.text('Keterkaitan belum tersedia. Muat ulang sebelum edit/hapus.'),
        findsOneWidget,
      );
      expect(
        t
            .widget<UiButton>(
              find.ancestor(
                of: find.text('Tambah transaksi'),
                matching: find.byWidgetPredicate((w) => w is UiButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(repo.operations, isEmpty);
      expect(find.text('Konfirmasi simpan'), findsNothing);
    },
  );

  testWidgets(
    'long transaction list keeps add reachable on narrow large-text phone',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = DashboardRepo()
        ..transactions = List.generate(15, (i) => transaction('$i'));
      await show(t, repo);
      await transactionsTab(t);
      await t.drag(find.byType(ListView).first, const Offset(0, -1000));
      await t.pumpAndSettle();
      expect(find.text('Tambah transaksi').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      await tap(t, find.text('Tambah transaksi'));
      expect(find.text('Tambah transaksi'), findsWidgets);
      expect(repo.operations, isEmpty);
    },
  );
  testWidgets(
    'transaction review canonicalizes decimal entry and correction preserves metadata',
    (t) async {
      final repo = DashboardRepo()..transactions = [transaction('one')];
      await show(t, repo);
      await transactionsTab(t);
      await tap(t, find.byTooltip('Tindakan transaksi'));
      await tap(t, find.text('Edit'));
      await t.enterText(
        find.byKey(const Key('transaction-amount')),
        '25000,50',
      );
      await tap(t, find.text('Tinjau'));
      expect(repo.operations, isEmpty);
      expect(find.text('Rp25.000,50'), findsOneWidget);
      expect(find.text('3 Jan 2026'), findsOneWidget);
      expect(find.text('07.00 WIB'), findsOneWidget);
      expect(find.text('Fleksibel'), findsOneWidget);
      await tap(t, find.text('Ubah detail'));
      expect(
        t
            .widget<TextField>(find.byKey(const Key('transaction-amount')))
            .controller!
            .text,
        '25000.50',
      );
      await tap(t, find.text('Tinjau'));
      await tap(t, find.text('Konfirmasi simpan'));
      expect(repo.operations.single.body['amount'], '25000.50');
      expect(
        DateTime.parse(repo.operations.single.body['occurred_at'] as String),
        DateTime.parse('2026-01-03T00:00:00Z'),
      );
      expect(repo.operations.single.body.containsKey('essentiality'), isFalse);
      await tap(t, find.text('Konfirmasi simpan'));
      expect(repo.operations.last, same(repo.operations.first));
      expect(
        t
            .widget<TextButton>(find.widgetWithText(TextButton, 'Ubah detail'))
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'invalid money has inline feedback, no review/write, and can be cancelled',
    (t) async {
      final repo = DashboardRepo();
      await show(t, repo);
      await tap(t, find.text('Tambah transaksi'));
      for (final amount in ['0', '25.000', '-1', '12,345']) {
        await t.enterText(find.byKey(const Key('transaction-amount')), amount);
        await tap(t, find.text('Tinjau'));
        expect(
          find.textContaining('Isi nominal lebih dari nol'),
          findsOneWidget,
        );
        expect(find.text('Konfirmasi simpan'), findsNothing);
        expect(repo.operations, isEmpty);
      }
      await tap(t, find.text('Batal'));
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );
}
