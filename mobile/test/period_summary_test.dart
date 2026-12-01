import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/period_summary.dart';

void main() {
  testWidgets('legacy period snapshot stays compact and categories expand', (
    t,
  ) async {
    const captureDir = String.fromEnvironment('CHAT_CAPTURE_DIR');
    final captureKey = GlobalKey();
    if (captureDir.isNotEmpty) {
      await t.runAsync(() async {
        final font = FontLoader('GeistSans');
        font.addFont(rootBundle.load('assets/fonts/Geist-Regular.otf'));
        font.addFont(rootBundle.load('assets/fonts/Geist-Bold.otf'));
        await font.load();
        final icons = FontLoader('MaterialIcons');
        icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await icons.load();
      });
    }
    Future<void> capture(String name) async {
      if (captureDir.isEmpty) return;
      await t.pumpAndSettle();
      final boundary =
          captureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(captureDir).create(recursive: true);
        await File(
          '$captureDir/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    t.view.physicalSize = const Size(320, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'GeistSans'),
        builder: (context, child) =>
            RepaintBoundary(key: captureKey, child: child!),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: PeriodSummary(
                  messageId: 'synthetic',
                  data: {
                    'period_start': '2026-01-05',
                    'period_end': '2026-01-10',
                    'as_of': '2026-01-10T05:00:00Z',
                    'timezone': 'Asia/Jakarta',
                    'recorded_balance': '-500000.50',
                    'income': '100000.00',
                    'expense': '600000.50',
                    'partial_coverage': true,
                    'categories': [
                      {
                        'category': 'Makan',
                        'income': '0.00',
                        'expense': '600000.50',
                      },
                    ],
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Data hanya tersedia'), findsOneWidget);
    expect(find.textContaining('Makan'), findsNothing);
    expect(find.textContaining('Acuan'), findsNothing);
    await capture('period-collapsed');
    await t.ensureVisible(find.text('Rincian kategori'));
    await t.tap(find.text('Rincian kategori'));
    await t.pumpAndSettle();
    expect(find.text('Makan'), findsOneWidget);
    expect(t.takeException(), isNull);
    await capture('period-expanded');
  });
}
