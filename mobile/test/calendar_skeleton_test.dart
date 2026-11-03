import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/ui/calendar_field.dart';
import 'package:hebat/ui/panels.dart';
import 'package:hebat/ui/theme.dart';
import 'package:hebat/features/ledger/transaction_time_field.dart';

void main() {
  testWidgets(
    'unknown draft time stays empty when clock selection is cancelled',
    (t) async {
      final value = TextEditingController();
      addTearDown(value.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionTimeField(
              controller: value,
              timezone: 'Asia/Jakarta',
              enabled: true,
              optional: true,
            ),
          ),
        ),
      );
      await t.tap(find.byKey(const Key('transaction-date')));
      await t.pumpAndSettle();
      await t.tap(find.text('Pilih'));
      await t.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      expect(value.text, isEmpty);
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(value.text, isEmpty);
    },
  );
  testWidgets(
    'calendar only: cancel preserves date, selection notifies, optional clear stays empty',
    (t) async {
      final value = TextEditingController(text: '2026-01-03');
      addTearDown(value.dispose);
      final changes = <String>[];
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: Scaffold(
            body: CalendarField(
              controller: value,
              label: 'Tanggal pembelian',
              timezone: 'Asia/Jayapura',
              optional: true,
              onChanged: changes.add,
            ),
          ),
        ),
      );
      await t.tap(find.text('3 Jan 2026'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<DatePickerDialog>(find.byType(DatePickerDialog))
            .initialEntryMode,
        DatePickerEntryMode.calendarOnly,
      );
      expect(find.byType(TextField), findsNothing);
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(value.text, '2026-01-03');
      expect(changes, isEmpty);
      await t.tap(find.text('3 Jan 2026'));
      await t.pumpAndSettle();
      await t.tap(find.text('4').last);
      await t.tap(find.text('Pilih'));
      await t.pumpAndSettle();
      expect(value.text, '2026-01-04');
      expect(changes, ['2026-01-04']);
      await t.tap(find.byTooltip('Hapus Tanggal pembelian'));
      await t.pumpAndSettle();
      expect(value.text, isEmpty);
      expect(changes, ['2026-01-04', '']);
    },
  );

  testWidgets(
    'disabled calendar and skeleton remain usable with large text in constrained spaces',
    (t) async {
      final value = TextEditingController();
      addTearDown(value.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: SizedBox(
                width: 280,
                child: Column(
                  children: [
                    CalendarField(
                      controller: value,
                      label: 'Tanggal pertama',
                      timezone: 'Asia/Jakarta',
                      enabled: false,
                    ),
                    const UiSkeleton(),
                    const SizedBox.square(
                      dimension: 20,
                      child: UiSkeleton(compact: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        t
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Pilih tanggal'),
            )
            .onPressed,
        isNull,
      );
      expect(value.text, isEmpty);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
