import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/ui/theme.dart';
import '../test/assistant_test.dart' show QueryAssistantFake;

void main() {
  testWidgets('capture actual structured assistant with synthetic data', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1500);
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
    final repo = QueryAssistantFake()
      ..answered = true
      ..presentation = jsonDecode(
        File(
          '../contracts/examples/assistant-presentation-v1.json',
        ).readAsStringSync(),
      );
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hebatMaterialTheme,
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Asisten'),
              actions: const [
                Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Contoh data'),
                ),
              ],
            ),
            body: AssistantScreen(
              repository: repo,
              close: () {},
              manual: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final directory = Directory('../tmp/assistant-structured');
    await t.runAsync(() => directory.create(recursive: true));
    Future<void> capture(String name) => t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File(
        '${directory.path}/$name.png',
      ).writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
    });

    await capture('structured');
    await t.ensureVisible(find.text('Dasar perhitungan'));
    await t.tap(find.text('Dasar perhitungan'));
    await t.pumpAndSettle();
    await capture('structured-details');
    expect(t.takeException(), isNull);
  });
}
