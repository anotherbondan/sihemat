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

class ConversationPreview extends QueryAssistantFake {
  ConversationPreview(this.prompt, Map<String, dynamic> reply) {
    answered = true;
    presentation = reply;
  }
  final String prompt;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    final result = await super.read(path);
    if (!path.endsWith('/messages')) return result;
    return {
      ...result,
      'messages': [
        ...(result['messages'] as List),
        {
          'id': 'example-user',
          'role': 'user',
          'content': prompt,
          'state': 'ready',
        },
      ],
    };
  }
}

void main() {
  testWidgets('capture populated AI conversation with synthetic replies', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final spec in [
      ('GeistSans', 'assets/fonts/Geist-Regular.otf'),
      ('GeistSans', 'assets/fonts/Geist-SemiBold.otf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await t.runAsync(() async {
        final loader = FontLoader(spec.$1)..addFont(rootBundle.load(spec.$2));
        await loader.load();
      });
    }
    final summary = <String, dynamic>{
      'schema_version': '1',
      'kind': 'summary',
      'status': 'recorded',
      'title': 'Arus kas bulan ini positif.',
      'subtitle': 'Ringkasan Oktober 2026',
      'columns': ['Tercatat'],
      'rows': [
        {
          'label': 'Pemasukan',
          'values': ['Rp2.500.000'],
        },
        {
          'label': 'Pengeluaran',
          'values': ['Rp975.000'],
        },
        {
          'label': 'Selisih arus kas',
          'values': ['+Rp1.525.000'],
        },
      ],
      'explanation':
          'Pemasukan lebih besar dari pengeluaran. Pengeluaran terbesar berasal dari sewa kamar, yaitu Rp850.000.',
      'next_step': '',
      'assumptions': ['Hanya transaksi yang sudah dikonfirmasi.'],
      'basis': 'Transaksi tercatat 1–31 Oktober 2026, Asia/Jakarta.',
      'notice': 'Ringkasan dari data tercatat, bukan jaminan saldo ke depan.',
    };
    final simulation =
        jsonDecode(
              File(
                '../contracts/examples/assistant-presentation-v1.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    // Keep this preview concise; all values remain literal synthetic fixture data.
    simulation['rows'] = (simulation['rows'] as List).take(2).toList();
    final specs = [
      (
        'AI_Ringkasan',
        'Bantu ringkas pemasukan dan pengeluaranku bulan ini, dong.',
        summary,
        const Size(390, 1100),
      ),
      (
        'AI_Simulasi',
        'Kalau beli barang Rp500.000, bagaimana perkiraan saldoku?',
        simulation,
        const Size(430, 1400),
      ),
    ];
    final boundaryKey = GlobalKey();
    final lock = ValueNotifier(false);
    addTearDown(lock.dispose);
    for (final spec in specs) {
      t.view.physicalSize = spec.$4;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: hebatMaterialTheme,
            home: Scaffold(
              appBar: AppBar(
                flexibleSpace: const DecoratedBox(
                  decoration: BoxDecoration(gradient: hebatHeaderGradient),
                ),
                title: const Text('Asisten'),
                actions: const [
                  Padding(
                    padding: EdgeInsets.only(right: 16),
                    child: Center(
                      child: Text(
                        'Contoh data',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
              body: AssistantScreen(
                repository: ConversationPreview(spec.$2, spec.$3),
                navigationLock: lock,
                close: () {},
                manual: () {},
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: 2,
                onDestinationSelected: (_) {},
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    label: 'Beranda',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.swap_horiz_rounded),
                    label: 'Transaksi',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline_rounded),
                    label: 'Asisten',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.show_chart_rounded),
                    label: 'Proyeksi',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // Show the question as well as the answer, instead of focusing only the newest answer.
      final list = t.widget<ListView>(find.byType(ListView).first);
      list.controller!.jumpTo(0);
      await t.pumpAndSettle();
      expect(find.text(spec.$2), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
        final shot = await boundary.toImage(pixelRatio: 2);
        final bytes = (await shot.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory('../tmp/ai-preview-20261201').create(recursive: true);
        await File(
          '../tmp/ai-preview-20261201/${spec.$1}.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        shot.dispose();
      });
    }
  });
}
