import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/assistant_reply.dart';

void main() {
  testWidgets('synthetic response visual captures', (t) async {
    const capture = String.fromEnvironment('CHAT_CAPTURE_DIR');
    if (capture.isEmpty) return;
    await t.runAsync(() async {
      final font = FontLoader('GeistSans');
      font.addFont(rootBundle.load('assets/fonts/Geist-Regular.otf'));
      font.addFont(rootBundle.load('assets/fonts/Geist-Bold.otf'));
      await font.load();
    });
    const samples = {
      'summary':
          '### Ringkasan bulan ini\n\n**Saldo tercatat Rp1.900.000,00.**\n\n- Pemasukan Rp2.000.000,00\n- Pengeluaran Rp100.000,00',
      'projection':
          '**Proyeksi bersyarat sampai 2026-12-31: Rp800.000,00.**\n\n**Saldo minimum: Rp500.000,00 pada 2026-12-20.**\n\nPerkiraan bergantung pada jadwal terkonfirmasi; bukan jaminan.',
      'simulation':
          '**Simulasi sementara; transaksi dan jadwal tidak berubah.**\n\n### Baseline\n\nSaldo akhir Rp800.000,00.\n\n### Skenario\n\n**Saldo akhir Rp300.000,00.**',
      'clarification':
          'Kapan rencana pembeliannya?\n\nJawab **besok** atau tanggal YYYY-MM-DD.\n\n1. Periksa tanggal pembelian.\n2. Kirim jawaban untuk melanjutkan.',
    };
    for (final entry in samples.entries) {
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'GeistSans'),
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AssistantReply(text: entry.value),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(capture).create(recursive: true);
        await File(
          '$capture/${entry.key}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets('paragraph spacing, heading hierarchy and inline emphasis', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AssistantReply(
            text:
                '# Ringkasan\n\nSaldo **-Rp500.000,50**\n\n*Bersyarat*\n\n### Rincian\n- Makan\n- Transport',
          ),
        ),
      ),
    );
    final bold =
        t.widget<Text>(find.text('Saldo -Rp500.000,50')).textSpan! as TextSpan;
    expect((bold.children![1] as TextSpan).style!.fontWeight, FontWeight.w700);
    final italic = t.widget<Text>(find.text('Bersyarat')).textSpan! as TextSpan;
    expect(
      (italic.children![1] as TextSpan).style!.fontStyle,
      FontStyle.italic,
    );
    expect(
      t.getTopLeft(find.text('Bersyarat')).dy -
          t.getBottomLeft(find.text('Saldo -Rp500.000,50')).dy,
      12,
    );
    expect(
      t.getTopLeft(find.text('Rincian')).dy -
          t.getBottomLeft(find.text('Bersyarat')).dy,
      20,
    );
    expect(
      t.getTopLeft(find.text('Transport')).dy -
          t.getBottomLeft(find.text('Makan')).dy,
      6,
    );
  });

  testWidgets('narrow large text wraps lists and preserves literal content', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Scaffold(
            body: SingleChildScrollView(
              child: AssistantReply(
                text:
                    r'**belum lengkap'
                    '\n\n'
                    r'\*\*nama\_jadwal\*\*'
                    '\n\n'
                    '1. Tinjau pengeluaran yang panjang agar daftar tetap terbaca di layar kecil.\n'
                    '2. Saldo -Rp500.000,50\n\n<img src=x>',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('**nama_jadwal**'), findsOneWidget);
    expect(find.text('**belum lengkap'), findsOneWidget);
    expect(find.text('Saldo -Rp500.000,50'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
