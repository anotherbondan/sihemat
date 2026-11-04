import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/planning/projection_chart.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'planning_test.dart' show PlanningFake, tap;

Map<String, dynamic> point(String day, String balance) => {
  'on': day,
  'balance': balance,
  'income': '0.00',
  'expense': '0.00',
};

Future<void> chart(WidgetTester t, List<Map<String, dynamic>> days) =>
    t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ProjectionChart(timeline: days),
            ),
          ),
        ),
      ),
    );

String? selected(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('projection-selected-balance'))).data;

void main() {
  testWidgets('history joins forecast with exact values and date navigation', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProjectionChart(
              history: [
                point('2026-01-01', '-10.01'),
                point('2026-01-02', '20.02'),
              ],
              timeline: [point('2026-01-03', '15.01')],
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Hari acuan'), findsNothing);
    expect(find.textContaining('Proyeksi ·'), findsOneWidget);
    expect(selected(t), 'Rp15,01');
    t
        .widget<Semantics>(find.byKey(const Key('projection-chart-semantics')))
        .properties
        .onDecrease!();
    await t.pump();
    expect(selected(t), 'Rp20,02');
    expect(find.textContaining('History ·'), findsOneWidget);
    t
        .widget<Semantics>(find.byKey(const Key('projection-chart-semantics')))
        .properties
        .onDecrease!();
    await t.pump();
    expect(selected(t), '-Rp10,01');
    expect(t.takeException(), isNull);
  });

  testWidgets('zoom, scrub and information keep exact backend details', (
    t,
  ) async {
    final days = List.generate(
      30,
      (i) => {
        ...point('2026-01-${(i + 1).toString().padLeft(2, '0')}', '1000000.00'),
        'daily_change': '-10.01',
      },
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProjectionChart(
              timeline: days,
              minimumBalance: '1000000.00',
              minimumOn: '2026-01-01',
              occurrences: const [
                {
                  'due_on': '2026-01-02',
                  'remaining': '10.01',
                  'source': 'Listrik',
                  'kind': 'expense',
                },
              ],
            ),
          ),
        ),
      ),
    );
    expect(selected(t), 'Rp1.000.000');
    expect(
      find.textContaining('Saldo terendah Rp1 jt pada 1 Jan'),
      findsOneWidget,
    );
    expect(find.textContaining('Rp10,01 dari 29 Jan'), findsOneWidget);
    await t.tap(find.text('7 hari'));
    await t.pump();
    expect(find.text('Proyeksi · 7 Jan'), findsOneWidget);
    final rect = t.getRect(find.byKey(const Key('projection-chart-plot')));
    await t.dragFrom(
      Offset(rect.left + 8, rect.center.dy),
      Offset((rect.width - 70) / 2, 0),
    );
    await t.pump();
    expect(find.text('Geser pada garis untuk memilih tanggal.'), findsNothing);
    expect(find.text('Listrik'), findsWidgets);
    await t.tapAt(Offset(rect.left + 8, rect.center.dy));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pump();
    expect(find.text('Proyeksi · 2 Jan'), findsOneWidget);
    await t.tap(find.byTooltip('Tentang grafik'));
    await t.pumpAndSettle();
    expect(find.text('Membaca proyeksi'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'tap and accessible date controls read exact negative and huge balances',
    (t) async {
      final days = [
        point('2026-01-01', '999999999999999999.99'),
        point('2026-01-02', '0.00'),
        point('2026-01-03', '-12345.67'),
      ];
      await chart(t, days);
      expect(selected(t), '-Rp12.345,67');
      t
          .widget<Semantics>(
            find.byKey(const Key('projection-chart-semantics')),
          )
          .properties
          .onDecrease!();
      await t.pump();
      expect(selected(t), 'Rp0');
      final plot = find.byKey(const Key('projection-chart-plot'));
      await t.tapAt(t.getTopLeft(plot) + const Offset(8, 80));
      await t.pump();
      expect(selected(t), 'Rp999.999.999.999.999.999,99');
      expect(
        t
            .widget<Semantics>(
              find.byKey(const Key('projection-chart-semantics')),
            )
            .properties
            .onDecrease,
        isNull,
      );
      t
          .widget<Semantics>(
            find.byKey(const Key('projection-chart-semantics')),
          )
          .properties
          .onIncrease!();
      await t.pump();
      expect(selected(t), 'Rp0');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('empty timeline does not fabricate a zero forecast', (t) async {
    await chart(t, []);
    expect(
      find.text('Belum ada data harian untuk digambarkan.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('projection-chart-plot')), findsNothing);
  });

  for (final balance in ['0.00', '-50000.00', '50000.00']) {
    testWidgets(
      'single and flat $balance series paint on a narrow large-text phone',
      (t) async {
        t.view.physicalSize = const Size(320, 800);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 1.8;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await chart(t, [point('2026-01-01', balance)]);
        expect(t.takeException(), isNull);
        await chart(t, [
          point('2026-01-01', balance),
          point('2026-01-02', balance),
        ]);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'long horizon keeps every daily point and resets for a new snapshot',
    (t) async {
      final days = List.generate(
        366,
        (i) => point(
          DateTime.utc(
            2026,
            1,
            1,
          ).add(Duration(days: i)).toIso8601String().substring(0, 10),
          i == 180 ? '-10.01' : '100.00',
        ),
      );
      await chart(t, days);
      final rect = t.getRect(find.byKey(const Key('projection-chart-plot')));
      await t.tapAt(
        Offset(rect.left + 8 + (rect.width - 70) * 180 / 365, rect.center.dy),
      );
      await t.pump();
      expect(selected(t), '-Rp10,01');
      await chart(t, [point('2027-01-01', '99.99')]);
      expect(selected(t), 'Rp99,99');
    },
  );

  testWidgets(
    'active projection shows chart while preserving incomplete-data warnings',
    (t) async {
      final repo = PlanningFake()
        ..timeline = [
          point('2026-02-01', '1200000.00'),
          point('2026-04-30', '-400000.00'),
        ];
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
      expect(find.byType(ProjectionChart), findsOneWidget);
      expect(find.textContaining('Perlu ditinjau'), findsWidgets);
      expect(repo.operations.single.path, 'projections');
      await tap(t, 'Rincian dan asumsi');
      expect(find.text('Hanya jadwal terkonfirmasi'), findsOneWidget);
      expect(repo.operations.length, 1);
    },
  );
}
