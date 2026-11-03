import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/features/warnings/warnings_screen.dart';
import 'package:hebat/ui/theme.dart';
import 'assistant_test.dart' show AssistantFake;

void main() {
  testWidgets(
    'schedule view explains confirmed records without dumping API objects',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: Scaffold(
            body: PlanningScreen(
              repository: DesignLedgerRepository(),
              close: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Pemilik kos'), findsOneWidget);
      expect(find.text('Rp850.000,00'), findsOneWidget);
      expect(find.text('Pengeluaran · Setiap bulan'), findsWidgets);
      expect(find.textContaining('{kind:'), findsNothing);
      expect(find.textContaining('Berlaku null'), findsNothing);
      expect(find.textContaining('Cakupan income'), findsNothing);
    },
  );

  testWidgets(
    'warnings have a single title, readable date and working return action',
    (t) async {
      var closed = false;
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: WarningsScreen(
            repository: DesignLedgerRepository(),
            close: () => closed = true,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Peringatan'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.textContaining('31 Okt 2026'), findsOneWidget);
      expect(find.textContaining('T09:00:00'), findsNothing);
      await t.tap(find.byType(BackButton));
      expect(closed, isTrue);
    },
  );

  testWidgets('conversation suggestions only fill the editable composer', (
    t,
  ) async {
    final repository = AssistantFake()
      ..created = false
      ..submitted = false;
    await t.pumpWidget(
      MaterialApp(
        theme: hebatMaterialTheme,
        home: Scaffold(
          body: AssistantScreen(
            repository: repository,
            close: () {},
            manual: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Catat pengeluaran'));
    await t.pump();
    expect(
      t
          .widget<TextField>(find.byKey(const Key('assistant-message-input')))
          .controller!
          .text,
      'Makan siang 25 ribu',
    );
    expect(repository.operations, isEmpty);
  });

  testWidgets('warnings remain usable with large text on a small phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: hebatMaterialTheme,
        home: WarningsScreen(
          repository: DesignLedgerRepository(),
          close: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Tinjau preferensi'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Tinjau preferensi'));
    await t.pumpAndSettle();
    expect(find.text('Tinjau preferensi').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
