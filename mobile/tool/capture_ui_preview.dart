import 'dart:io';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/health/health_screen.dart';
import 'package:hebat/features/auth/consent_gate.dart';
import 'package:hebat/ui/theme.dart';
import '../test/support/auth_fakes.dart';

class PreviewConsentRepository extends DesignLedgerRepository {
  @override
  Future<Map<String, dynamic>> read(String path) async => path == 'consent'
      ? {
          'accepted': false,
          'required': true,
          'version': 'ui-preview',
          'notice':
              'Contoh pemberitahuan penelitian untuk pratinjau UI. Ini bukan persetujuan peserta asli.',
          'contact': 'Kontak contoh',
          'research_material_retention':
              'Informasi retensi ditampilkan di sini.',
          'operational_retention':
              'Data pada screenshot ini seluruhnya sintetis.',
        }
      : super.read(path);
}

class PendingHealthRepository implements HealthRepository {
  final pending = Completer<HealthSnapshot>();
  @override
  Future<HealthSnapshot> check() => pending.future;
  @override
  void close() {}
}

void main() {
  testWidgets('capture synthetic modern phone views', (t) async {
    t.view.physicalSize = const Size(390, 844);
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
    await t.runAsync(() => Directory('../tmp').create(recursive: true));
    final key = GlobalKey();
    Future<void> mount(Widget child) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(RepaintBoundary(key: key, child: child));
      await t.pumpAndSettle();
    }

    Widget home() => HebatApp(
      repository: MockHealthRepository(),
      ledger: DesignLedgerRepository(),
      designMode: true,
    );
    Future<void> capture(String name) async {
      expect(t.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final shot = await boundary.toImage(pixelRatio: 2);
        final data = await shot.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '../tmp/modern-$name.png',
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
    for (final label in ['Beranda', 'Transaksi', 'Asisten', 'Proyeksi']) {
      final tab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );
      await t.tap(tab);
      await t.pumpAndSettle();
      if (label == 'Asisten') {
        await t.enterText(
          find.byKey(const Key('assistant-message-input')),
          'Makan siang 25 ribu',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pumpAndSettle();
      }
      if (label == 'Proyeksi') {
        await t.tap(find.text('Hitung proyeksi'));
        await t.pumpAndSettle();
        await Scrollable.ensureVisible(
          t.element(
            find.byKey(const ValueKey('projection-result-Perkiraan saldo')),
          ),
          alignment: 0.04,
        );
        await t.pumpAndSettle();
      }
      await capture(label.toLowerCase());
      if (label == 'Transaksi') {
        await press(find.text('Laporan transaksi'));
        await capture('laporan-transaksi');
        await t.drag(
          find.byKey(const Key('transaction-report-page')),
          const Offset(0, -420),
        );
        await t.pumpAndSettle();
        await capture('laporan-transaksi-detail');
        await press(find.byType(BackButton));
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
      if (page == 'saldo-awal') {
        await press(find.text('Tinjau'));
        await capture('tinjau-saldo');
      } else if (page == 'tambah-transaksi') {
        await t.enterText(find.byKey(const Key('transaction-amount')), '25000');
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pumpAndSettle();
        await press(find.text('Tinjau'));
        await capture('tinjau-transaksi');
      }
    }
    final auth = TestAuth();
    await mount(
      HebatApp(
        repository: MockHealthRepository(),
        auth: auth,
        profiles: TestProfiles(auth),
      ),
    );
    await t.runAsync(
      () => precacheImage(
        const AssetImage('assets/branding/google-g.png'),
        key.currentContext!,
      ),
    );
    await t.pumpAndSettle();
    await capture('login');
    await mount(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hebatMaterialTheme,
        home: Builder(
          builder: (context) => ConsentGate(
            repository: PreviewConsentRepository(),
            logout: () async {},
            child: const SizedBox(),
          ),
        ),
      ),
    );
    await capture('persetujuan');
    await mount(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hebatMaterialTheme,
        home: Builder(
          builder: (context) =>
              HealthScreen(repository: MockHealthRepository()),
        ),
      ),
    );
    await capture('koneksi');
    await mount(home());
    await press(find.byTooltip('Profil akun'));
    await press(find.text('Jadwal'));
    await press(find.text('Tambah jadwal'));
    await press(find.text('Pilih tanggal').first);
    await capture('calendar');
    await mount(home());
    await press(find.text('Tambah transaksi'));
    await press(find.byKey(const Key('transaction-time')));
    await capture('clock');
    await mount(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hebatMaterialTheme,
        home: HealthScreen(repository: PendingHealthRepository()),
      ),
    );
    await capture('loading');
    await t.pumpWidget(const SizedBox());
    await auth.dispose();
  });
}
