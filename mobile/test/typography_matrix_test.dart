import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/ui/theme.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/features/warnings/warnings_screen.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/assistant/assistant_reply.dart';
import 'package:hebat/features/auth/auth_gate.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/transaction_report_screen.dart';
import 'support/auth_fakes.dart';
import 'package:hebat/features/auth/consent_gate.dart';
import 'package:hebat/features/ledger/transaction_review.dart';

class _Setup extends DesignLedgerRepository {
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'consent') {
      return {
        'accepted': false,
        'required': true,
        'version': 'synthetic',
        'notice':
            'Prototipe penelitian. Periksa setiap draft sebelum konfirmasi.',
        'contact': 'Peneliti sintetis',
        'research_material_retention': '30 hari',
        'operational_retention': 'Maksimum 30 hari setelah penelitian selesai.',
      };
    }
    final data = await super.read(path);
    return path == 'onboarding'
        ? {...data, 'opening_at': null, 'onboarding_complete': false}
        : data;
  }
}

class _Health implements HealthRepository {
  @override
  Future<HealthSnapshot> check() async => const HealthSnapshot(
    postgres: DependencyStatus.up,
    redis: DependencyStatus.up,
  );
  @override
  void close() {}
}

void main() {
  testWidgets('screen typography adapts at three widths and double text size', (
    t,
  ) async {
    const out = String.fromEnvironment('CHAT_CAPTURE_DIR');
    await t.runAsync(() async {
      for (final family in ['GeistSans', 'MaterialIcons']) {
        final loader = FontLoader(family);
        loader.addFont(
          rootBundle.load(
            family == 'GeistSans'
                ? 'assets/fonts/Geist-Regular.otf'
                : 'fonts/MaterialIcons-Regular.otf',
          ),
        );
        if (family == 'GeistSans') {
          loader.addFont(rootBundle.load('assets/fonts/Geist-Bold.otf'));
        }
        await loader.load();
      }
    });
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final width in [320, 390, 600]) {
      for (final scale in [1.0, 2.0]) {
        t.view.physicalSize = Size(width.toDouble(), 1100);
        t.view.devicePixelRatio = 1;
        final repo = DesignLedgerRepository();
        final signedOut = TestAuth();
        final signedIn = TestAuth(uid: 'synthetic-a');
        final screens = <String, Widget>{
          'consent': ConsentGate(
            repository: _Setup(),
            logout: () async {},
            child: const SizedBox(),
          ),
          'onboarding': LedgerScreen(repository: _Setup(), logout: () async {}),
          'review': const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: TransactionReview(
                amount: '123456789.50',
                kind: 'expense',
                description: 'Pembelian sintetis',
                occurredAt: '2026-11-12T03:00:00Z',
                timezone: 'Asia/Jakarta',
                category: 'Belanja',
                additional: [],
              ),
            ),
          ),
          'login': AuthGate(
            auth: signedOut,
            profiles: TestProfiles(signedOut),
            health: _Health(),
          ),
          'profile': ProfileScreen(
            auth: signedIn,
            profiles: TestProfiles(signedIn),
            ledger: repo,
          ),
          'report': TransactionReportScreen(repository: repo),
          'dashboard': LedgerScreen(repository: repo, logout: () async {}),
          'projection': Scaffold(
            body: PlanningScreen(repository: repo, close: () {}),
          ),
          'forecast': Scaffold(
            body: PlanningScreen(
              repository: repo,
              close: () {},
              initialProjection: true,
            ),
          ),
          'warnings': WarningsScreen(repository: repo, close: () {}),
          'assistant': Scaffold(
            body: AssistantScreen(
              repository: repo,
              close: () {},
              manual: () {},
            ),
          ),
          'reply': const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: AssistantReply(
                text:
                    '# Kesimpulan\n\nSaldo **-Rp500.000,50**.\n\n## Data belum lengkap\n\nPerkiraan bersyarat, bukan jaminan.\n\n### Rincian per bulan\n- Januari: Rp100.000,00\n- Februari: -Rp500.000,50',
              ),
            ),
          ),
        };
        for (final entry in screens.entries) {
          final key = GlobalKey();
          await t.pumpWidget(
            MaterialApp(
              theme: hebatMaterialTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: RepaintBoundary(key: key, child: child!),
              ),
              home: Material(child: entry.value),
            ),
          );
          await t.pumpAndSettle();
          if (entry.key == 'forecast') {
            await t.tap(find.text('Hitung proyeksi'));
            await t.pumpAndSettle();
          }
          expect(
            t.takeException(),
            isNull,
            reason: '${entry.key} $width $scale',
          );
          if (out.isNotEmpty) {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await t.runAsync(() async {
              final image = await boundary.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await Directory(out).create(recursive: true);
              await File(
                '$out/${entry.key}-$width-$scale.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await t.pumpWidget(const SizedBox());
        }
        await signedOut.dispose();
        await signedIn.dispose();
      }
    }
  });
}
