import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/planning/projection_details.dart';
import 'package:hebat/design/projection_preview_repository.dart';
import 'package:hebat/features/health/health_repository.dart';

void main() {
  testWidgets('capture actual projection page through the bottom', (t) async {
    t.view.physicalSize = const Size(390, 920);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final entry in [
      (
        'packages/shadcn_flutter/GeistSans',
        'packages/shadcn_flutter/lib/fonts/Geist-Regular.otf',
      ),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      final loader = FontLoader(entry.$1)..addFont(rootBundle.load(entry.$2));
      await t.runAsync(loader.load);
    }
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: HebatApp(
          repository: MockHealthRepository(),
          ledger: ProjectionPreviewRepository(),
          designMode: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Proyeksi'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Hitung proyeksi'));
    await t.pumpAndSettle();
    Future<void> capture(String name) async {
      expect(t.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('../tmp').create(recursive: true);
        await File('../tmp/$name.png').writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    final list = t.widget<ListView>(find.byKey(const Key('planning-page')));
    final controller = list.controller!;
    controller.jumpTo(0);
    await t.pumpAndSettle();
    await capture('projection-page-top');
    for (var i = 0; i < 4; i++) {
      controller.jumpTo(controller.position.maxScrollExtent);
      await t.pumpAndSettle();
    }
    expect(find.text('Muat ulang').hitTestable(), findsOneWidget);
    await capture('projection-page-bottom');
    final height = (920 + controller.position.maxScrollExtent).ceilToDouble();
    controller.jumpTo(0);
    t.view.physicalSize = Size(390, height);
    await t.pumpAndSettle();
    await capture('projection-page-full');

    Future<void> toggle(String title) async {
      final target = find.text(title).first;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> section(String title, String name) async {
      final tile = find
          .ancestor(
            of: find.text(title).first,
            matching: find.byType(ExpansionTile),
          )
          .first;
      if (title == 'Rincian dan asumsi') {
        final sectionHeight = t.getSize(tile).height;
        t.view.physicalSize = Size(390, sectionHeight + 230);
        await t.pumpAndSettle();
      }
      await Scrollable.ensureVisible(
        t.element(find.text(title).first),
        alignment: 0,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final bounds = t.getRect(
        find
            .ancestor(
              of: find.text(title).first,
              matching: find.byType(ExpansionTile),
            )
            .first,
      );
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await (boundary.debugLayer! as OffsetLayer).toImage(
          bounds,
          pixelRatio: 2,
        );
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('../tmp/$name.png').writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await toggle('Rincian dan asumsi');
    await toggle('Tabel harian');
    await section('Rincian dan asumsi', 'projection-details-expanded');
    final horizontal = find
        .byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        )
        .first;
    await t.drag(horizontal, const Offset(-800, 0));
    await t.pumpAndSettle();
    await section('Rincian dan asumsi', 'projection-details-balances');
    await toggle('Periode proyeksi');
    await section('Periode proyeksi', 'projection-period-expanded');
    await toggle('Simulasi pengeluaran');
    await section('Simulasi pengeluaran', 'projection-simulation-expanded');
    expect(find.text('Pembelian sekali'), findsWidgets);
    expect(find.text('Coba simulasi'), findsWidgets);
    t.view.physicalSize = const Size(390, 6000);
    await t.pumpAndSettle();
    controller.jumpTo(0);
    await t.pumpAndSettle();
    // PageStorage retains expanded panels when scrolling recreates a list child.
    if (find.text('Asumsi').evaluate().isEmpty) {
      await toggle('Rincian dan asumsi');
    }
    if (find.text('Dalam rupiah').evaluate().isEmpty) {
      await toggle('Tabel harian');
    }
    if (find.text('Hitung sampai').evaluate().isEmpty) {
      await toggle('Periode proyeksi');
    }
    if (find.text('Pembelian sekali').evaluate().isEmpty) {
      await toggle('Simulasi pengeluaran');
    }
    await t.pumpAndSettle();
    final start = t.getTopLeft(find.byType(ProjectionStatus)).dy;
    final end = t.getBottomRight(find.text('Muat ulang')).dy + 44;
    final root =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await (root.debugLayer! as OffsetLayer).toImage(
        Rect.fromLTRB(0, start - 16, 390, end + 16),
        pixelRatio: 2,
      );
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await File(
        '../tmp/projection-refined-sections.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      img.dispose();
    });
  });
}
