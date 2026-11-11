import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/ui/theme.dart';
import '../test/ambient_warning_test.dart' show AmbientRepo;
import '../test/warnings_test.dart' show PermissionFake;

class WarningPreview extends AmbientRepo {
  @override
  Future<Map<String, dynamic>> read(String path) async {
    final data = await super.read(path);
    if (path == 'onboarding') {
      return {
        ...data,
        'safe_balance': safe,
        'missing_setup_fields': [
          'income_schedules',
          'expense_schedules',
          'warning_preferences',
        ],
      };
    }
    if (path != 'dashboard') return data;
    return {
      ...data,
      'recorded_balance': below == true ? '350000.00' : '600000.00',
      'period_closing_balance': below == true ? '350000.00' : '600000.00',
      'expense': below == true ? '1150000.00' : '900000.00',
      'categories': [
        {'category': 'Freelance', 'income': '500000.00', 'expense': '0.00'},
        {
          'category': 'Kebutuhan',
          'income': '0.00',
          'expense': below == true ? '1150000.00' : '900000.00',
        },
      ],
    };
  }
}

void main() {
  testWidgets('capture current-balance warning and recovery with push denied', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final spec in [
      ('GeistSans', 'assets/fonts/Geist-Regular.otf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      final font = FontLoader(spec.$1)..addFont(rootBundle.load(spec.$2));
      await t.runAsync(font.load);
    }
    final repo = WarningPreview();
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hebatMaterialTheme,
          home: Column(
            children: [
              Expanded(
                child: LedgerScreen(
                  repository: repo,
                  logout: () async {},
                  pushPermissions: PermissionFake(),
                ),
              ),
              const Material(
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: EdgeInsets.all(6),
                    child: Text(
                      'Contoh data · pratinjau tampilan',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> capture(String name) => t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final shot = await boundary.toImage();
      final bytes = (await shot.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory('../tmp/ambient-warning').create(recursive: true);
      await File(
        '../tmp/ambient-warning/$name.png',
      ).writeAsBytes(bytes.buffer.asUint8List());
      shot.dispose();
    });
    await capture('below-safe');
    repo.below = false;
    await t.tap(find.byTooltip('Muat ulang'));
    await t.pumpAndSettle();
    await capture('recovered');
    expect(t.takeException(), isNull);
  });
}
