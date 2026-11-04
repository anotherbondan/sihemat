import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/planning/projection_chart.dart';
import 'package:hebat/ui/theme.dart';

void main() {
  testWidgets('capture synthetic joined projection', (t) async {
    t.view.physicalSize = const Size(390, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final font = FontLoader('packages/shadcn_flutter/GeistSans')
      ..addFont(
        rootBundle.load('packages/shadcn_flutter/lib/fonts/Geist-Regular.otf'),
      );
    await t.runAsync(font.load);
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await t.runAsync(icons.load);
    final key = GlobalKey();
    Map<String, dynamic> point(int day, String balance) => {
      'on': '2026-10-${day.toString().padLeft(2, '0')}',
      'balance': balance,
      if (day == 14) 'daily_change': '-200000.00',
    };
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hebatMaterialTheme,
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Proyeksi saldo',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(label: Text('Contoh data')),
                      ),
                      const SizedBox(height: 16),
                      ProjectionChart(
                        minimumBalance: '1500000.00',
                        minimumOn: '2026-10-14',
                        maximumOn: '2026-10-11',
                        safeBalance: '1000000.00',
                        occurrences: const [
                          {
                            'due_on': '2026-10-09',
                            'kind': 'expense',
                            'source': 'Belanja mingguan',
                            'remaining': '300000.00',
                          },
                          {
                            'due_on': '2026-10-11',
                            'kind': 'income',
                            'source': 'Honor proyek',
                            'remaining': '500000.00',
                          },
                          {
                            'due_on': '2026-10-14',
                            'kind': 'expense',
                            'source': 'Sewa kos',
                            'remaining': '200000.00',
                          },
                        ],
                        history: [
                          point(1, '1800000.00'),
                          point(2, '1600000.00'),
                          point(3, '1500000.00'),
                          point(4, '2200000.00'),
                          point(5, '2000000.00'),
                          point(6, '1900000.00'),
                          point(7, '2400000.00'),
                        ],
                        timeline: [
                          point(8, '2200000.00'),
                          point(9, '1900000.00'),
                          point(10, '1800000.00'),
                          point(11, '2300000.00'),
                          point(12, '2100000.00'),
                          point(13, '1700000.00'),
                          point(14, '1500000.00'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    Future<void> capture(String name) => t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('../tmp').create(recursive: true);
      await File('../tmp/$name.png').writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
    await capture('projection-history-preview');
    final plot = t.getRect(find.byKey(const Key('projection-chart-plot')));
    await t.tapAt(
      Offset(plot.left + 68 + (plot.width - 88) * 10 / 13, plot.center.dy),
    );
    await t.pump();
    await capture('projection-scrub-preview');
  });
}
