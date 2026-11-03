import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/effective_time.dart';
import 'package:hebat/features/ledger/transaction_time_field.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';

import 'ledger_test.dart' show TestLedger;
import 'planning_test.dart' show PlanningFake;

Future<void> tap(WidgetTester t, String text) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
  if (find.text(text).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.text(text),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(find.text(text));
  await t.pumpAndSettle();
  await t.tap(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  test('WIB conversion preserves instant and handles UTC date rollover', () {
    final instant = DateTime.parse('2026-11-01T20:45:12.123456Z');
    expect(effectiveTimeIso(instant), '2026-11-02T03:45:12.123456+07:00');
    expect(DateTime.parse(effectiveTimeIso(instant)), instant);
    expect(
      formatEffectiveTime(instant.toIso8601String()),
      '02/11/2026 03:45:12 WIB',
    );
    expect(
      formatEffectiveTime('2026-01-01T23:30:00-05:00'),
      '02/01/2026 11:30:00 WIB',
    );
  });

  test('missing offsets and normalized impossible dates are rejected', () {
    for (final value in [
      '2026-11-02T03:45:00',
      '2026-02-30T03:45:00+07:00',
      '2026-11-02T24:00:00+07:00',
      '2026-11-02T03:45:00+25:00',
      'not a time',
    ]) {
      expect(parseEffectiveTime(value), isNull, reason: value);
    }
  });

  test(
    'whole rupiah and exact decimals normalize without rounding or floats',
    () {
      expect(canonicalMoneyInput('1000000'), '1000000.00');
      expect(canonicalMoneyInput(' 50000 '), '50000.00');
      expect(canonicalMoneyInput('-1000'), '-1000.00');
      expect(canonicalMoneyInput('0.5'), '0.50');
      expect(
        canonicalMoneyInput('999999999999999999.99'),
        '999999999999999999.99',
      );
      for (final input in [
        '1000.001',
        '1e6',
        '1.000.000',
        '1,000',
        '01',
        '1000000000000000000',
        '',
      ]) {
        expect(canonicalMoneyInput(input), isNull, reason: input);
      }
    },
  );

  testWidgets('calendar then 24-hour clock updates ISO with explicit +07:00', (
    t,
  ) async {
    final value = TextEditingController(text: '2026-11-01T20:45:12.123456Z');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EffectiveTimeField(controller: value)),
      ),
    );
    expect(t.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    expect(find.text('02/11/2026 03:45:12 WIB'), findsOneWidget);
    await t.tap(find.byTooltip('Pilih tanggal dan jam efektif'));
    await t.pumpAndSettle();
    expect(
      t.widget<DatePickerDialog>(find.byType(DatePickerDialog)).initialDate,
      DateTime(2026, 11, 2),
    );
    await t.tap(find.text('3'));
    await tap(t, 'Pilih tanggal');
    final dialog = t.widget<TimePickerDialog>(find.byType(TimePickerDialog));
    expect(dialog.initialTime, const TimeOfDay(hour: 3, minute: 45));
    await t.tap(find.byIcon(Icons.keyboard_outlined));
    await t.pumpAndSettle();
    final inputs = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(EditableText),
    );
    await t.enterText(inputs.first, '14');
    await t.enterText(inputs.last, '30');
    await tap(t, 'Pilih jam');
    expect(value.text, '2026-11-03T14:30:12.123456+07:00');
    expect(find.text('03/11/2026 14:30:12 WIB'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    value.dispose();
  });

  testWidgets('canceling either picker leaves the previous instant untouched', (
    t,
  ) async {
    final value = TextEditingController(text: '2026-11-01T20:45:00Z');
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EffectiveTimeField(controller: value)),
      ),
    );
    await t.tap(find.byTooltip('Pilih tanggal dan jam efektif'));
    await t.pumpAndSettle();
    await tap(t, 'Batal');
    expect(value.text, '2026-11-01T20:45:00Z');
    await t.tap(find.byTooltip('Pilih tanggal dan jam efektif'));
    await t.pumpAndSettle();
    await t.tap(find.text('3'));
    await tap(t, 'Pilih tanggal');
    await tap(t, 'Batal');
    expect(value.text, '2026-11-01T20:45:00Z');
    await t.pumpWidget(const SizedBox());
    value.dispose();
  });

  testWidgets(
    'whole-rupiah opening reviews before sending canonical money and WIB',
    (t) async {
      final repo = TestLedger()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, '1000000');
      await t.enterText(find.byType(TextField).last, '50000');
      t
              .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
              .controller
              .text =
          '2026-11-01T20:45:00Z';
      await tap(t, 'Tinjau');
      expect(repo.operations, isEmpty);
      expect(find.text('Tinjau: Rp1.000.000,00'), findsOneWidget);
      expect(find.text('Batas aman: Rp50.000,00'), findsOneWidget);
      expect(find.text('Tanggal saldo awal: 2 Nov 2026'), findsOneWidget);
      expect(find.text('Waktu lengkap'), findsNothing);
      await tap(t, 'Konfirmasi simpan');
      expect(repo.operations.single.body['opening_balance'], '1000000.00');
      expect(repo.operations.single.body['safe_balance'], '50000.00');
      expect(
        repo.operations.single.body['opening_at'],
        '2026-11-02T03:45:00.000+07:00',
      );
    },
  );

  testWidgets(
    'opening date uses account calendar without a clock or cutoff drift',
    (t) async {
      final value = TextEditingController(text: '2026-01-01T16:45:12.123456Z');
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EffectiveTimeField(
              controller: value,
              dateOnly: true,
              timezone: 'Asia/Jayapura',
            ),
          ),
        ),
      );
      expect(find.text('2 Jan 2026'), findsOneWidget);
      expect(find.textContaining('(WIT)'), findsOneWidget);
      await t.tap(find.byTooltip('Pilih tanggal saldo awal'));
      await t.pumpAndSettle();
      await t.tap(find.text('3'));
      await t.tap(find.widgetWithText(TextButton, 'Pilih tanggal'));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(find.text('3 Jan 2026'), findsOneWidget);
      // 01:45:12 in WIT is preserved, including precision and the account zone.
      expect(value.text, '2026-01-02T16:45:12.123456Z');
      await t.tap(find.byTooltip('Pilih tanggal saldo awal'));
      await t.pumpAndSettle();
      await tap(t, 'Batal');
      expect(value.text, '2026-01-02T16:45:12.123456Z');
      await t.pumpWidget(const SizedBox());
      value.dispose();
    },
  );

  for (final entry in {'0': '0.00', '-12345,50': '-12345.50'}.entries) {
    testWidgets(
      'opening amount ${entry.key} stays exact and requires confirmation',
      (t) async {
        t.view.physicalSize = const Size(360, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final repo = TestLedger()..fail = true;
        await t.pumpWidget(
          MaterialApp(
            home: LedgerScreen(repository: repo, logout: () async {}),
          ),
        );
        await t.pumpAndSettle();
        final amount = find.byKey(const Key('opening-amount'));
        expect(
          t.widget<TextField>(amount).keyboardType,
          const TextInputType.numberWithOptions(decimal: true, signed: true),
        );
        await t.enterText(amount, entry.key);
        await tap(t, 'Tinjau');
        expect(repo.operations, isEmpty);
        expect(find.text('Waktu lengkap'), findsNothing);
        await tap(t, 'Konfirmasi simpan');
        expect(repo.operations.single.body['opening_balance'], entry.value);
      },
    );
  }

  testWidgets(
    'bad amount has an inline error instead of blaming a valid time',
    (t) async {
      final repo = TestLedger();
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, '1000000.001');
      await tap(t, 'Tinjau');
      expect(
        t.widget<TextField>(find.byType(TextField).first).decoration!.errorText,
        contains('maksimal 2 angka desimal'),
      );
      expect(
        t.widget<EffectiveTimeField>(find.byType(EffectiveTimeField)).errorText,
        isNull,
      );
      expect(repo.operations, isEmpty);
    },
  );

  testWidgets('active transaction form uses picker and rejects zero amounts', (
    t,
  ) async {
    final repo = PlanningFake();
    await t.pumpWidget(
      MaterialApp(
        home: LedgerScreen(repository: repo, logout: () async {}),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, 'Tambah transaksi');
    expect(find.byType(TransactionTimeField), findsOneWidget);
    expect(find.byKey(const Key('transaction-date')), findsOneWidget);
    expect(find.byKey(const Key('transaction-time')), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '0');
    await tap(t, 'Tinjau');
    expect(find.textContaining('Isi nominal lebih dari nol'), findsOneWidget);
    expect(repo.operations, isEmpty);
  });

  testWidgets(
    'transaction review cannot edit fields behind an existing pending body',
    (t) async {
      final repo = PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Tambah transaksi');
      await t.enterText(find.byType(TextField).first, '25000');
      t
              .widget<TransactionTimeField>(find.byType(TransactionTimeField))
              .controller
              .text =
          '2026-11-01T20:45:00Z';
      await tap(t, 'Tinjau');
      expect(find.byType(TransactionTimeField), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Waktu: 2 Nov 2026, 03.45 WIB'), findsOneWidget);
      expect(repo.operations, isEmpty);
      await tap(t, 'Konfirmasi simpan');
      expect(repo.operations.single.body['amount'], '25000.00');
      expect(
        repo.operations.single.body['occurred_at'],
        '2026-11-02T03:45:00.000+07:00',
      );
    },
  );
}
