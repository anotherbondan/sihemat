import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/structured_reply.dart';
import 'package:hebat/ui/theme.dart';

Map<String, dynamic> presentationFixture() =>
    jsonDecode(
          File(
            '../contracts/examples/assistant-presentation-v1.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  test(
    'shared backend display contract rejects incomplete and future formats',
    () {
      expect(StructuredReply.tryParse(presentationFixture()), isNotNull);
      for (final change in [
        {'schema_version': '2'},
        {
          'columns': ['Only one'],
        },
        {
          'rows': [
            {
              'label': 'Saldo',
              'values': ['300000'],
            },
          ],
        },
        {
          'rows': [
            {
              'label': 'Saldo',
              'values': [800000, 300000],
            },
          ],
        },
        {'status': 'safe'},
        {'basis': null},
      ]) {
        expect(
          StructuredReply.tryParse({...presentationFixture(), ...change}),
          isNull,
        );
      }
    },
  );

  for (final narrow in [false, true]) {
    testWidgets(
      'structured comparison remains readable ${narrow ? 'on small phone with large text' : 'as a table'}',
      (t) async {
        t.view.physicalSize = Size(narrow ? 320 : 480, 1000);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final value = presentationFixture();
        if (narrow) {
          (value['rows'] as List).first['values'] = [
            '-Rp999.999.999.999.999.999,99',
            '-Rp300.000,01',
          ];
        }
        await t.pumpWidget(
          MaterialApp(
            theme: hebatMaterialTheme,
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  textScaler: TextScaler.linear(narrow ? 1.8 : 1),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: StructuredAssistantReply(
                    reply: StructuredReply.tryParse(value)!,
                    messageId: 'synthetic',
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.text('Perkiraan saldo berada di bawah batas aman.'),
          findsOneWidget,
        );
        expect(find.byType(Table), narrow ? findsNothing : findsOneWidget);
        expect(find.textContaining('Acuan 10 Januari'), findsNothing);
        await t.ensureVisible(find.text('Dasar perhitungan'));
        await t.tap(find.text('Dasar perhitungan'));
        await t.pumpAndSettle();
        expect(find.textContaining('Acuan 10 Januari'), findsOneWidget);
        expect(
          find.text('Pembelian sekali Rp500.000 pada 11 Januari 2026.'),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}
