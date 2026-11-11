import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/transaction_review.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/features/planning/projection_chart.dart';
import 'package:hebat/ui/text_field.dart';
import 'assistant_test.dart' as assistant;
import 'planning_test.dart' as planning;

class ComparisonRepo extends planning.PlanningFake {
  Future<Map<String, dynamic>> snapshot() async {
    final result = await super.save(LedgerOperation('POST', 'projections', {}));
    operations.removeLast();
    return {
      ...result,
      'minimum_on': '2026-02-02',
      'timeline': [
        {
          'on': '2026-02-01',
          'balance': '1200000.00',
          'income': '0.00',
          'expense': '0.00',
        },
        {
          'on': '2026-02-02',
          'balance': '600000.00',
          'income': '0.00',
          'expense': '600000.00',
        },
      ],
      'ending_balance': '600000.00',
      'minimum_balance': '600000.00',
    };
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    final baseline = await snapshot();
    operations.add(op);
    if (op.path != 'simulations') return baseline;
    return {
      'financial_revision': 1,
      'baseline': baseline,
      'scenario': {
        ...baseline,
        'ending_balance': '100000.50',
        'minimum_balance': '100000.50',
        'timeline': [
          {
            'on': '2026-02-01',
            'balance': '1200000.00',
            'income': '0.00',
            'expense': '0.00',
          },
          {
            'on': '2026-02-02',
            'balance': '100000.50',
            'income': '0.00',
            'expense': '1099999.50',
          },
        ],
      },
      'ending_delta': '-499999.50',
      'minimum_delta': '-499999.50',
      'deterioration': null,
    };
  }
}

void main() {
  testWidgets(
    'periods request backend snapshots and simulation cancellation restores baseline without writes',
    (t) async {
      final repo = ComparisonRepo();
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
      for (final entry in const {
        '30d': '30 hari',
        '3m': '3 bulan',
        '6m': '6 bulan',
        '12m': '12 bulan',
      }.entries) {
        await planning.tap(t, entry.value);
        expect(repo.operations.last.body['horizon'], entry.key);
        expect(repo.operations.last.path, 'projections');
        expect(find.byKey(const Key('projection-period-30d')), findsOneWidget);
      }
      await planning.tap(t, 'Coba simulasi pembelian');
      await planning.fill(t, 'Pembelian sekali', '499.999,50');
      await planning.fill(t, 'Tanggal pembelian', '2026-02-02');
      await planning.tap(t, 'Coba simulasi');
      expect(repo.operations.last.body['purchase_amount'], '499999.50');
      final chart = t.widget<ProjectionChart>(
        find.byType(ProjectionChart).first,
      );
      expect(chart.compact, true);
      expect(chart.comparison.last['balance'], '600000.00');
      expect(chart.timeline.last['balance'], '100000.50');
      final count = repo.operations.length;
      await planning.tap(t, 'Batalkan simulasi');
      t
          .widget<ListView>(find.byKey(const Key('planning-page')))
          .controller!
          .jumpTo(0);
      await t.pumpAndSettle();
      expect(repo.operations, hasLength(count));
      expect(
        t
            .widget<ProjectionChart>(find.byType(ProjectionChart).first)
            .comparison,
        isEmpty,
      );
      expect(
        t
            .widget<Text>(
              find.byKey(const Key('projection-selected-balance')).first,
            )
            .data,
        'Rp600.000',
      );
      expect(
        repo.operations.every(
          (o) => ['projections', 'simulations'].contains(o.path),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'assistant corrections keep cents exact and require another explicit confirmation',
    (t) async {
      final repo = assistant.AssistantFake();
      await assistant.open(t, repo);
      await assistant.tap(t, 'Koreksi dan review draft');
      final input = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is UiTextField && w.decoration.labelText == 'Nominal (Rp)',
        ),
        matching: find.byType(TextField),
      );
      await t.ensureVisible(input);
      await t.enterText(input, '30.000,50');
      t.testTextInput.hide();
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await assistant.tap(t, 'Tinjau kembali');
      expect(repo.operations.single.method, 'PATCH');
      expect(repo.operations.single.body['item']['amount'], '30000.50');
      await assistant.tap(t, 'Ubah detail');
      expect(repo.operations, hasLength(1));
      expect(find.text('Konfirmasi simpan'), findsNothing);
      await assistant.tap(t, 'Tinjau kembali');
      expect(
        repo.operations.every((o) => !o.path.endsWith('/confirm')),
        isTrue,
      );
      await assistant.tap(t, 'Konfirmasi simpan');
      expect(repo.operations.last.path, endsWith('/confirm'));
    },
  );

  testWidgets('unreviewed or incomplete advisory result cannot confirm', (
    t,
  ) async {
    final repo = assistant.AssistantFake();
    repo.data['reviewed_draft'] = {
      ...repo.data['reviewed_draft'] as Map<String, dynamic>,
      'reviewed': false,
    };
    await assistant.open(t, repo);
    await assistant.tap(t, 'Koreksi dan review draft');
    await assistant.tap(t, 'Tinjau kembali');
    await assistant.tap(t, 'Konfirmasi simpan');
    expect(repo.operations, hasLength(1));
  });

  testWidgets(
    'manual review correction does not save until final confirmation',
    (t) async {
      final repo = planning.PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await planning.tap(t, 'Tambah transaksi');
      await planning.fill(t, 'Nominal', '25000.50');
      await planning.tap(t, 'Tinjau');
      expect(find.byType(TransactionReview), findsOneWidget);
      expect(find.text('Rp25.000,50'), findsOneWidget);
      await planning.tap(t, 'Ubah detail');
      expect(repo.operations, isEmpty);
      await planning.fill(t, 'Nominal', '30000.50');
      await planning.tap(t, 'Tinjau');
      expect(find.text('Rp30.000,50'), findsOneWidget);
      await planning.tap(t, 'Konfirmasi simpan');
      expect(repo.operations.single.body['amount'], '30000.50');
    },
  );

  testWidgets(
    'review supports huge exact values, unknown time and 1.8x text at 320px',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: TransactionReview(
                amount: '999999999999999999.99',
                kind: null,
                description: 'Pengeluaran yang perlu dikoreksi',
                occurredAt: null,
                occurredOn: null,
                timezone: 'Asia/Jakarta',
                category: null,
                notice: 'Waktu belum dipilih.',
                additional: [Text('Penandaan: belum ditentukan')],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Rp999.999.999.999.999.999,99'), findsOneWidget);
      expect(find.text('Belum dipilih'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
