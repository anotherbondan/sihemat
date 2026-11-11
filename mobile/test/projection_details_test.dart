import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/planning/projection_form.dart';
import 'package:hebat/features/planning/projection_details.dart';

void main() {
  test(
    'simulation input preserves exact IDR grouping and rejects invalid amounts',
    () {
      expect(projectionMoneyInput('500.000'), '500000.00');
      expect(projectionMoneyInput('200.000,25'), '200000.25');
      expect(projectionMoneyInput('500000.00'), '500000.00');
      expect(projectionMoneyInput('1,50'), '1.50');
      expect(
        projectionMoneyInput('999.999.999.999.999.999,99'),
        '999999999999999999.99',
      );
      for (final value in [
        '0',
        '-1',
        '1.2345',
        '1.23.456',
        '1000000000000000000',
        '',
      ]) {
        expect(projectionMoneyInput(value), isNull, reason: value);
      }
    },
  );
  testWidgets('unknown forecast risk never renders an all-clear status', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProjectionStatus(
            data: {
              'status': 'needs_review',
              'forecast_below_safe': null,
              'starts_on': '2026-10-08',
              'ends_on': '2026-10-14',
            },
          ),
        ),
      ),
    );
    expect(find.text('Data perlu ditinjau'), findsOneWidget);
    expect(
      find.text('Status batas aman belum dapat disimpulkan'),
      findsOneWidget,
    );
    expect(find.text('Tidak ada hari di bawah batas aman'), findsNothing);
  });
  testWidgets('expanded details preserve huge negative cents at large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ProjectionDetails(
                onReview: null,
                data: {
                  'recorded_balance': '-999999999999999999.99',
                  'ending_balance': '-999999999999999999.99',
                  'minimum_balance': '-999999999999999999.99',
                  'forecast_below_safe': null,
                  'first_below_safe': null,
                  'as_of': '2026-10-07T12:00:00+07:00',
                  'timezone': 'Asia/Jakarta',
                  'assumptions': ['Hanya jadwal terkonfirmasi'],
                  'unresolved': [],
                  'occurrences': [],
                  'timeline': [
                    {
                      'on': '2026-10-08',
                      'income': '0.00',
                      'expense': '0.00',
                      'balance': '-999999999999999999.99',
                    },
                  ],
                },
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Dasar perhitungan'));
    await t.pumpAndSettle();
    expect(find.text('-Rp999.999.999.999.999.999,99'), findsNWidgets(3));
    await t.ensureVisible(find.text('Rincian tanggal'));
    await t.tap(find.text('Rincian tanggal'));
    await t.pumpAndSettle();
    expect(find.text('Dalam rupiah'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
