import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/ui/theme.dart';

void main() {
  testWidgets(
    'capture selected monthly transaction page with synthetic records',
    (t) async {
      t.view.physicalSize = const Size(390, 1300);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final spec in [
        ('GeistSans', 'assets/fonts/Geist-Regular.otf'),
        ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ]) {
        final loader = FontLoader(spec.$1)..addFont(rootBundle.load(spec.$2));
        await t.runAsync(loader.load);
      }
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: hebatMaterialTheme,
            home: LedgerScreen(
              repository: DesignLedgerRepository(),
              logout: () async {},
              exampleData: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Transaksi'),
        ),
      );
      await t.pumpAndSettle();
      Future<void> capture(String name) => t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final shot = await boundary.toImage();
        final bytes = (await shot.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory('../tmp/monthly-transactions').create(recursive: true);
        await File(
          '../tmp/monthly-transactions/$name.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        shot.dispose();
      });
      await capture('summary');
      await t.ensureVisible(find.text('Rincian kategori pengeluaran'));
      await t.tap(find.text('Rincian kategori pengeluaran'));
      await t.pumpAndSettle();
      t.widget<ListView>(find.byType(ListView).first).controller!.jumpTo(0);
      await t.pumpAndSettle();
      await capture('categories');
      expect(t.takeException(), isNull);
    },
  );
}
