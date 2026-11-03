import 'package:flutter/material.dart';
import 'support/picker_actions.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/display_time.dart';
import 'package:hebat/features/ledger/money_input.dart';
import 'package:hebat/features/ledger/transaction_time_field.dart';

void main() {
  test('readable money prefills preserve exact confirmed values', () {
    for (final value in [
      '0.00',
      '-1000.00',
      '12345.50',
      '-0.01',
      '999999999999999999.99',
    ]) {
      expect(canonicalMoneyInput(moneyForEditing(value), signed: true), value);
    }
  });
  test(
    'money entry is exact, accepts decimal comma, rejects grouping and rounding',
    () {
      expect(canonicalMoneyInput('25000'), '25000.00');
      expect(canonicalMoneyInput(' 25000,5 '), '25000.50');
      expect(canonicalMoneyInput('25000.50'), '25000.50');
      expect(
        canonicalMoneyInput('999999999999999999,99'),
        '999999999999999999.99',
      );
      for (final invalid in [
        '25.000',
        '25,000',
        '1.000,50',
        '1e3',
        '-1',
        '1.234',
        '01',
        '1000000000000000000',
        '',
      ]) {
        expect(canonicalMoneyInput(invalid), isNull, reason: invalid);
      }
      expect(canonicalMoneyInput('-123,45', signed: true), '-123.45');
    },
  );

  test(
    'calendar conversions use explicit account zone across midnight and UTC fallback',
    () {
      final local = ledgerLocalTime(
        '2026-01-31T18:30:12.123Z',
        'Asia/Jakarta',
      )!;
      expect(local, DateTime.utc(2026, 2, 1, 1, 30, 12, 123));
      expect(
        ledgerCalendarTimestamp(local, 'Asia/Jakarta'),
        '2026-01-31T18:30:12.123Z',
      );
      expect(
        ledgerCalendarTimestamp(
          DateTime.utc(2026, 2, 1, 1, 30),
          'Europe/Paris',
        ),
        '2026-02-01T01:30:00.000Z',
      );
      expect(ledgerLocalTime('2026-01-01T01:00:00', 'Asia/Jakarta'), isNull);
    },
  );

  testWidgets(
    'calendar cancel preserves timestamp; selected date/time use account zone',
    (t) async {
      final controller = TextEditingController(
        text: '2026-01-03T05:34:12.123Z',
      );
      addTearDown(controller.dispose);
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: TransactionTimeField(
                controller: controller,
                timezone: 'Asia/Jakarta',
                enabled: true,
              ),
            ),
          ),
        ),
      );
      await t.tap(find.byKey(const Key('transaction-date')));
      await t.pumpAndSettle();
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(controller.text, '2026-01-03T05:34:12.123Z');
      await t.tap(find.byKey(const Key('transaction-date')));
      await t.pumpAndSettle();
      await t.tap(find.text('2').last);
      await t.tap(find.text('Pilih'));
      await t.pumpAndSettle();
      expect(controller.text, '2026-01-02T05:34:12.123Z');
      await t.tap(find.byKey(const Key('transaction-time')));
      await t.pumpAndSettle();
      expect(
        t
            .widget<TimePickerDialog>(find.byType(TimePickerDialog))
            .initialEntryMode,
        TimePickerEntryMode.dialOnly,
      );
      await selectClock(t, 13, 45);
      await t.tap(find.text('Pilih'));
      await t.pumpAndSettle();
      expect(controller.text, '2026-01-02T06:45:00.000Z');
      expect(t.takeException(), isNull);
    },
  );
}
