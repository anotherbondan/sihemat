import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/ui/theme.dart';

void main() {
  testWidgets('capture appendix screens from real Flutter widgets', (t) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final spec in [
      ('GeistSans', 'assets/fonts/Geist-Regular.otf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await t.runAsync(() async {
        final loader = FontLoader(spec.$1)..addFont(rootBundle.load(spec.$2));
        await loader.load();
      });
    }
    final key = GlobalKey();
    Widget home() => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: hebatMaterialTheme,
      home: LedgerScreen(
        repository: DesignLedgerRepository(),
        logout: () async {},
        exampleData: true,
      ),
    );
    Future<void> mount(Widget child) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(key: key, child: child));
      await t.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final shot = await boundary.toImage(pixelRatio: 2);
        final data = await shot.toByteData(format: ui.ImageByteFormat.png);
        await Directory('../tmp/redesign-20261201').create(recursive: true);
        await File(
          '../tmp/redesign-20261201/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        shot.dispose();
      });
    }

    Future<void> press(Finder target) async {
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await mount(home());
    await capture('beranda');
    for (final label in ['Transaksi', 'Asisten', 'Proyeksi']) {
      await mount(home());
      await press(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await capture(label.toLowerCase());
      if (label == 'Proyeksi') {
        await press(find.text('Hitung proyeksi'));
        await t.ensureVisible(
          find.byKey(const ValueKey('projection-result-Perkiraan saldo')),
        );
        await t.pumpAndSettle();
        await capture('proyeksi-hasil');
      }
    }
    for (final page in [
      'profil',
      'peringatan',
      'saldo-awal',
      'jadwal',
      'tambah-transaksi',
    ]) {
      await mount(home());
      if (page == 'peringatan') {
        await press(find.byTooltip('Peringatan'));
      } else if (page == 'tambah-transaksi') {
        await press(find.text('Tambah transaksi'));
      } else {
        await press(find.byTooltip('Profil akun'));
        if (page == 'saldo-awal') {
          await press(find.text('Koreksi saldo awal / batas aman'));
        } else if (page == 'jadwal') {
          await press(find.text('Jadwal'));
        }
      }
      await capture(page);
    }
  });
}
