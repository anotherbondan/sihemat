import 'package:hebat/ui/text_field.dart';
import 'package:hebat/ui/calendar_field.dart';
import 'package:hebat/ui/panels.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'support/auth_fakes.dart';

class PlanningFake implements LedgerRepository {
  final operations = <LedgerOperation>[];
  String recordedBalance = '2000000.00';
  List<Map<String, dynamic>> timeline = [];
  List<Map<String, dynamic>> scheduleItems = [];
  bool readFailure = false;
  bool fail = false, conflict = false, invalid = false;
  Completer<Map<String, dynamic>>? delayed;
  final setup = <String, dynamic>{
    'financial_revision': 1,
    'timezone': 'Asia/Jakarta',
    'opening_at': '2026-01-01T00:00:00Z',
    'missing_setup_fields': [
      'income_schedules',
      'expense_schedules',
      'warning_preferences',
    ],
  };
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (readFailure) throw LedgerFailure.unavailable;
    if (path == 'onboarding') return setup;
    if (path == 'schedules') {
      return {
        'financial_revision': 1,
        'items': scheduleItems,
        'next_cursor': null,
      };
    }
    if (path == 'dashboard') {
      return {
        'financial_revision': 1,
        'as_of': '2026-01-30T00:00:00Z',
        'recorded_balance': recordedBalance,
        'period_opening_balance': '2000000.00',
        'period_closing_balance': '2000000.00',
        'income': '0.00',
        'expense': '0.00',
        'categories': [],
      };
    }
    if (path.startsWith('occurrences')) {
      return {
        'financial_revision': 1,
        'items': [
          {
            'schedule_id': 'synthetic-schedule',
            'occurrence_on': '2026-01-31',
            'due_on': '2026-01-31',
            'source': 'Sewa',
            'amount': '600000.00',
            'remaining': '600000.00',
            'allocated': '0.00',
            'closed': false,
          },
        ],
        'next_cursor': null,
      };
    }
    if (path.endsWith('/allocations')) {
      return {'financial_revision': 1, 'allocations': []};
    }
    return {'financial_revision': 1, 'items': [], 'next_cursor': null};
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    operations.add(op);
    if (invalid) throw LedgerFailure.invalid;
    if (conflict) throw LedgerFailure.stale;
    if (fail) throw LedgerFailure.unavailable;
    if (delayed != null) return delayed!.future;
    if (op.path == 'projections') {
      final fixture =
          jsonDecode(
                File(
                  '../contracts/examples/planning-v0.1.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      return {
        'financial_revision': 1,
        'as_of': '2026-01-31T00:00:00Z',
        'timezone': 'Asia/Jakarta',
        'rule_version': 'm4-calendar-v1',
        'status': 'needs_review',
        'starts_on': '2026-02-01',
        'ends_on': '2026-04-30',
        ...fixture['expected_baseline'] as Map<String, dynamic>,
        'forecast_below_safe': null,
        'first_below_safe': null,
        'issues': ['income_coverage_missing'],
        'assumptions': ['Hanya jadwal terkonfirmasi'],
        'unresolved': [],
        'occurrences': [],
        'timeline': timeline,
      };
    }
    return {'financial_revision': 2};
  }

  @override
  void close() {}
}

Future<void> tap(WidgetTester t, String text) async {
  final target = text == 'Muat ulang jadwal'
      ? find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data == 'Muat ulang' || w.data == 'Muat ulang jadwal'),
        )
      : find.text(text);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  final f = target.last;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> fill(WidgetTester t, String label, String text) async {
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
        .onDateChanged(DateTime.parse(text));
    await t.tap(find.text('Pilih'));
    await t.pumpAndSettle();
    return;
  }
  final f = find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is UiTextField && w.decoration.labelText == label,
    ),
    matching: find.byType(TextField),
  );
  await t.ensureVisible(f);
  await t.enterText(f, text);
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

void main() {
  for (final input in ['600000', '600.000', '600.000,50']) {
    testWidgets('schedule $input survives HTTP save and reload from profile', (
      t,
    ) async {
      final auth = TestAuth(uid: 'schedule-owner');
      addTearDown(auth.dispose);
      final data = PlanningFake();
      var revision = 1;
      final writes = <Map<String, dynamic>>[];
      final expected = input.endsWith(',50') ? '600000.50' : '600000.00';
      final repository = HttpLedgerRepository(
        baseUrl: Uri.parse('http://localhost'),
        auth: auth,
        client: MockClient((request) async {
          final path = request.url.path.replaceFirst('/api/v1/', '');
          if (request.method == 'GET') {
            final result = await data.read(path);
            return http.Response(
              jsonEncode({...result, 'financial_revision': revision}),
              200,
            );
          }
          expect(request.method, 'POST');
          expect(path, 'schedules');
          expect(request.headers['Idempotency-Key'], isNotEmpty);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          writes.add(body);
          // Match the backend's exact-money contract rather than accepting any
          // string as the in-memory planning fake does.
          if (body['amount'] != expected) return http.Response('{}', 422);
          expect(body['expected_revision'], revision);
          expect(body.containsKey('user_id'), isFalse);
          final schedule = {
            'id': 'saved-schedule',
            'versions': [
              {
                'effective_from': '2026-01-31',
                'effective_until': null,
                'rule': {...body}..remove('expected_revision'),
              },
            ],
          };
          data.scheduleItems.add(schedule);
          revision++;
          return http.Response(
            jsonEncode({'financial_revision': revision, 'schedule': schedule}),
            200,
          );
        }),
      );
      addTearDown(repository.close);
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repository, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Profil akun'));
      await t.pumpAndSettle();
      await tap(t, 'Jadwal');
      expect(find.text('To Be Soon'), findsNothing);
      await tap(t, 'Tambah jadwal');
      await fill(t, 'Nominal estimasi IDR (600000.00)', input);
      await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
      await fill(t, 'Sumber / uraian', 'Sewa terencana');
      await tap(t, 'Tinjau jadwal');
      expect(writes, isEmpty);
      expect(find.text('Nominal estimasi: $expected'), findsOneWidget);
      await tap(t, 'Konfirmasi simpan jadwal');
      expect(writes, hasLength(1));
      expect(find.text('Konfirmasi simpan jadwal'), findsNothing);
      await tap(t, 'Edit jadwal');
      final amount = t.widget<UiTextField>(
        find.byWidgetPredicate(
          (w) =>
              w is UiTextField &&
              w.decoration.labelText == 'Nominal estimasi IDR (600000.00)',
        ),
      );
      expect(amount.controller!.text, expected);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'invalid schedule stays editable and never reaches confirmation',
    (t) async {
      final repo = PlanningFake();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanningScreen(repository: repo, close: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Tambah jadwal');
      for (final amount in ['', '0', '-100', '1,234', 'abc']) {
        await fill(t, 'Nominal estimasi IDR (600000.00)', amount);
        await tap(t, 'Tinjau jadwal');
        expect(find.text('Konfirmasi simpan jadwal'), findsNothing);
        expect(
          find.textContaining('Isi nominal lebih dari nol'),
          findsOneWidget,
        );
      }
      await fill(t, 'Nominal estimasi IDR (600000.00)', '600000');
      await tap(t, 'Tinjau jadwal');
      expect(find.text('Pilih tanggal pertama jadwal.'), findsOneWidget);
      await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
      await fill(t, 'Tanggal akhir opsional YYYY-MM-DD', '2026-01-30');
      await tap(t, 'Tinjau jadwal');
      expect(find.textContaining('Tanggal akhir harus'), findsOneWidget);
      await fill(t, 'Tanggal akhir opsional YYYY-MM-DD', '2026-02-28');
      await tap(t, 'Tinjau jadwal');
      expect(
        find.text('Isi sumber / uraian, maksimal 500 karakter.'),
        findsOneWidget,
      );
      expect(repo.operations, isEmpty);
    },
  );

  testWidgets('server rejection preserves schedule fields for correction', (
    t,
  ) async {
    final repo = PlanningFake()..invalid = true;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlanningScreen(repository: repo, close: () {}),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, 'Tambah jadwal');
    await fill(t, 'Nominal estimasi IDR (600000.00)', '600000');
    await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
    await fill(t, 'Sumber / uraian', 'Sewa');
    await tap(t, 'Tinjau jadwal');
    await tap(t, 'Konfirmasi simpan jadwal');
    expect(
      find.text('Input ditolak. Periksa isian lalu tinjau kembali.'),
      findsOneWidget,
    );
    expect(find.text('Sewa'), findsOneWidget);
    await fill(t, 'Nominal estimasi IDR (600000.00)', '650000');
    await tap(t, 'Tinjau jadwal');
    expect(repo.operations, hasLength(1));
    repo.invalid = false;
    await tap(t, 'Konfirmasi simpan jadwal');
    expect(repo.operations.last.body['amount'], '650000.00');
    expect(repo.operations.last.key, isNot(repo.operations.first.key));
  });

  for (final simulationFailure in [false, true]) {
    testWidgets(
      'old projection is removed after ${simulationFailure ? 'stale simulation' : 'failed refresh'}',
      (t) async {
        final repo = PlanningFake();
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlanningScreen(
                repository: repo,
                close: () {},
                initialProjection: true,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, 'Hitung proyeksi');
        await tap(t, 'Dasar perhitungan');
        expect(find.text('Rp1.900.000'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('projection-result-Perkiraan saldo')),
          findsOneWidget,
        );
        if (simulationFailure) {
          await tap(t, 'Coba simulasi pembelian');
          await fill(t, 'Pembelian sekali', '500.000');
          await fill(t, 'Tanggal pembelian', '2026-02-01');
          repo.conflict = true;
          await tap(t, 'Coba simulasi');
          expect(repo.operations.last.body['purchase_amount'], '500000.00');
        } else {
          repo.readFailure = true;
          await tap(t, 'Muat ulang jadwal');
        }
        expect(
          find.byKey(const ValueKey('projection-result-Perkiraan saldo')),
          findsNothing,
        );
        expect(t.takeException(), isNull);
        repo.readFailure = false;
        repo.conflict = false;
        await tap(t, 'Muat ulang jadwal');
        await tap(t, 'Hitung proyeksi');
        expect(
          find.byKey(const ValueKey('projection-result-Perkiraan saldo')),
          findsOneWidget,
        );
      },
    );
  }
  testWidgets('stopped schedules remain readable without financial fields', (
    t,
  ) async {
    final repo = PlanningFake()
      ..scheduleItems = [
        {
          'id': 'stopped',
          'versions': [
            {
              'effective_from': '2026-01-01',
              'effective_until': null,
              'rule': {'stopped': true},
            },
          ],
        },
      ];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlanningScreen(repository: repo, close: () {}),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Jadwal dihentikan'), findsOneWidget);
  });
  testWidgets(
    'bottom navigation refreshes after a child and cannot abandon an uncertain write',
    (t) async {
      final repo = PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      Future<void> destination(String label) async {
        final target = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        );
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await destination('Proyeksi');
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );
      repo.recordedBalance = '1900000.00';
      await destination('Beranda');
      expect(
        t.widget<Text>(find.byKey(const Key('recorded-balance'))).data,
        'Rp1.900.000,00',
      );
      await destination('Proyeksi');
      await tap(t, 'Jadwal');
      await tap(t, 'Tambah jadwal');
      await fill(t, 'Nominal estimasi IDR (600000.00)', '600000.00');
      await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
      await fill(t, 'Sumber / uraian', 'Sewa');
      await tap(t, 'Tinjau jadwal');
      await tap(t, 'Konfirmasi simpan jadwal');
      final operation = repo.operations.single;
      final nav = t.widget<NavigationBar>(find.byType(NavigationBar));
      expect(nav.onDestinationSelected, isNull);
      expect(
        nav.destinations.cast<NavigationDestination>().every((d) => !d.enabled),
        true,
      );
      await destination('Beranda');
      expect(find.byType(PlanningScreen), findsOneWidget);
      await tap(t, 'Konfirmasi simpan jadwal');
      expect(repo.operations.last, same(operation));
    },
  );
  testWidgets(
    'schedule review and unknown retry keep exact key and body; double tap blocked',
    (t) async {
      final repo = PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanningScreen(repository: repo, close: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Tambah jadwal');
      await fill(t, 'Nominal estimasi IDR (600000.00)', '600000.00');
      await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
      await fill(t, 'Sumber / uraian', 'Sewa');
      expect(repo.operations, isEmpty);
      await tap(t, 'Tinjau jadwal');
      expect(repo.operations, isEmpty);
      await tap(t, 'Konfirmasi simpan jadwal');
      expect(repo.operations.length, 1);
      final old = repo.operations.single;
      expect(old.body['amount'], '600000.00');
      await tap(t, 'Konfirmasi simpan jadwal');
      expect(repo.operations.last, same(old));
      repo.fail = false;
      repo.delayed = Completer();
      final button = find.text('Konfirmasi simpan jadwal');
      await t.tap(button);
      await t.pump();
      await t.tap(button);
      await t.pump();
      expect(repo.operations.length, 3);
      repo.delayed!.complete({'financial_revision': 2});
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'conditional projection shows completeness and stale requires reload',
    (t) async {
      final repo = PlanningFake();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanningScreen(
              repository: repo,
              close: () {},
              initialProjection: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Hitung proyeksi');
      expect(find.textContaining('perlu ditinjau'), findsWidgets);
      expect(
        find.text('Status batas aman belum dapat disimpulkan'),
        findsOneWidget,
      );
      await tap(t, 'Dasar perhitungan');
      expect(find.text('-Rp400.000'), findsNWidgets(3));
      expect(find.text('Belum dapat disimpulkan'), findsOneWidget);
      repo.conflict = true;
      t
          .widget<ListView>(find.byKey(const Key('planning-page')))
          .controller!
          .jumpTo(0);
      await t.pumpAndSettle();
      await tap(t, '3 bulan');
      expect(
        find.text('Proyeksi kedaluwarsa. Muat ulang dan tinjau.'),
        findsOneWidget,
      );
      expect(
        t
            .widget<UiButton>(find.widgetWithText(UiButton, 'Hitung proyeksi'))
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets(
    'manual transaction sends only user selected allocation atomically',
    (t) async {
      final repo = PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Tambah transaksi');
      await fill(t, 'Nominal', '150000.00');
      await tap(t, 'Hubungkan ke jadwal (opsional)');
      await tap(t, 'Pilih occurrence untuk realisasi');
      final dropdown = find.byType(DropdownButton<String>).last;
      await t.ensureVisible(dropdown);
      await t.pumpAndSettle();
      await t.tap(dropdown);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Sewa').last);
      await t.pumpAndSettle();
      await fill(t, 'Nominal realisasi IDR (100000.00)', '100000.00');
      await tap(t, 'Tambahkan realisasi ke review');
      await tap(t, 'Tinjau');
      expect(repo.operations, isEmpty);
      await tap(t, 'Konfirmasi simpan');
      expect(repo.operations.single.body['allocations'], [
        {
          'schedule_id': 'synthetic-schedule',
          'occurrence_on': '2026-01-31',
          'amount': '100000.00',
        },
      ]);
    },
  );
  testWidgets(
    'account switch removes pending schedule and ignores late response',
    (t) async {
      final auth = TestAuth(uid: 'a');
      final repo = PlanningFake();
      await t.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repo,
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Proyeksi');
      await tap(t, 'Jadwal');
      await tap(t, 'Tambah jadwal');
      await fill(t, 'Nominal estimasi IDR (600000.00)', '123456.00');
      await fill(t, 'Tanggal pertama YYYY-MM-DD', '2026-01-31');
      await fill(t, 'Sumber / uraian', 'A only');
      await tap(t, 'Tinjau jadwal');
      repo.delayed = Completer();
      await t.tap(find.text('Konfirmasi simpan jadwal'));
      await t.pump();
      auth.switchTo('b');
      await t.pumpAndSettle();
      expect(find.text('Konfirmasi simpan jadwal'), findsNothing);
      expect(find.textContaining('A only'), findsNothing);
      repo.delayed!.complete({'financial_revision': 2});
      await t.pumpAndSettle();
      expect(find.byType(PlanningScreen), findsNothing);
      await t.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );
  testWidgets(
    'narrow large-text projection retains uncertainty and expandable simulation',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = PlanningFake();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlanningScreen(
              repository: repo,
              close: () {},
              initialProjection: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Hitung proyeksi');
      await tap(t, 'Coba simulasi pembelian');
      await fill(t, 'Pembelian sekali', '500.000');
      expect(repo.operations.single.path, 'projections');
      expect(t.takeException(), isNull);
    },
  );
}
