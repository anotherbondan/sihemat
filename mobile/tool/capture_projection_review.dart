import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/ui/theme.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import '../test/assistant_test.dart' as assistant;
import '../test/planning_test.dart' as planning;

class ScreenPreviewRepo extends planning.PlanningFake {
  Map<String, dynamic> snapshot({bool scenario = false}) {
    final days = <Map<String, dynamic>>[];
    for (var i = 0; i < 30; i++) {
      final date = DateTime.utc(
        2026,
        11,
        12,
      ).add(Duration(days: i)).toIso8601String().substring(0, 10);
      final amount = date.compareTo('2026-12-05') >= 0
          ? (scenario ? '250000.00' : '550000.00')
          : date.compareTo('2026-11-25') >= 0
          ? (scenario ? '400000.00' : '700000.00')
          : date.compareTo('2026-11-20') >= 0
          ? (scenario ? '600000.00' : '900000.00')
          : date.compareTo('2026-11-18') >= 0 && scenario
          ? '1400000.00'
          : date.compareTo('2026-11-15') >= 0
          ? '1700000.00'
          : '1200000.00';
      days.add({
        'on': date,
        'balance': amount,
        'income': const {'2026-11-15': '500000.00'}[date] ?? '0.00',
        'expense': (scenario && date == '2026-11-18')
            ? '300000.00'
            : const {
                    '2026-11-20': '800000.00',
                    '2026-11-25': '200000.00',
                    '2026-12-05': '150000.00',
                  }[date] ??
                  '0.00',
      });
    }
    return {
      'financial_revision': 1,
      'as_of': '2026-11-11T06:00:00Z',
      'timezone': 'Asia/Jakarta',
      'starts_on': '2026-11-12',
      'ends_on': '2026-12-11',
      'status': 'complete',
      'recorded_balance': '1200000.00',
      'safe_balance': '500000.00',
      'minimum_balance': scenario ? '250000.00' : '550000.00',
      'minimum_on': '2026-12-05',
      'ending_balance': scenario ? '250000.00' : '550000.00',
      'forecast_below_safe': scenario,
      'first_below_safe': scenario ? '2026-11-25' : null,
      'timeline': days,
      'history': [],
      'issues': [],
      'unresolved': [],
      'occurrences': [],
      'assumptions': ['Hanya jadwal terkonfirmasi. Angka bersih per hari.'],
    };
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async =>
      op.path == 'simulations'
      ? {
          'baseline': snapshot(),
          'scenario': snapshot(scenario: true),
          'ending_delta': '-300000.00',
          'minimum_delta': '-300000.00',
          'financial_revision': 1,
        }
      : snapshot();
}

void main() {
  testWidgets(
    'capture redesigned projection and transaction review using synthetic data',
    (t) async {
      t.view.physicalSize = const Size(390, 1100);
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
      final key = GlobalKey();
      Future<void> mount(String title, Widget screen) async {
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: hebatMaterialTheme,
              home: Scaffold(
                appBar: AppBar(
                  title: Text(title),
                  actions: const [
                    Center(
                      child: Padding(
                        padding: EdgeInsets.only(right: 16),
                        child: Text(
                          'Contoh data',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
                body: screen,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> capture(String name) => t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final shot = await boundary.toImage();
        final bytes = (await shot.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory(
          '../tmp/projection-review-redesign',
        ).create(recursive: true);
        await File(
          '../tmp/projection-review-redesign/$name.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        shot.dispose();
      });
      final repo = ScreenPreviewRepo();
      await mount(
        'Proyeksi',
        PlanningScreen(repository: repo, close: () {}, initialProjection: true),
      );
      await planning.tap(t, 'Hitung proyeksi');
      await capture('projection');
      await planning.tap(t, 'Coba simulasi pembelian');
      await planning.fill(t, 'Pembelian sekali', '300.000');
      await planning.fill(t, 'Tanggal pembelian', '2026-11-18');
      await planning.tap(t, 'Coba simulasi');
      await capture('projection-simulation');
      final drafts = assistant.AssistantFake();
      for (final name in ['draft', 'reviewed_draft']) {
        final draft = drafts.data[name] as Map<String, dynamic>;
        draft['item'] = {
          ...draft['item'] as Map<String, dynamic>,
          'amount': '25000.00',
          'description': 'Makan siang',
          'category': 'Makanan',
          'kind': 'expense',
          'income_source': null,
        };
      }
      await mount(
        'Asisten',
        AssistantScreen(repository: drafts, close: () {}, manual: () {}),
      );
      await assistant.tap(t, 'Koreksi dan review draft');
      await assistant.tap(t, 'Tinjau kembali');
      await capture('transaction-review');
      await assistant.tap(t, 'Ubah detail');
      await capture('transaction-correction');
      expect(t.takeException(), isNull);
    },
  );
}
