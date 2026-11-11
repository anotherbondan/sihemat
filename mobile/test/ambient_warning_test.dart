import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/warnings/balance_warning.dart';
import 'package:hebat/features/warnings/warnings_screen.dart';
import 'package:hebat/ui/theme.dart';
import 'dashboard_test.dart' show DashboardRepo;
import 'warnings_test.dart' show PermissionFake;

class AmbientRepo extends DashboardRepo {
  String? safe = '500000.00';
  bool? below = true;
  bool warningFailure = false;
  int warningRevision = 3;
  List<Map<String, dynamic>> episodes = [];
  Completer<Map<String, dynamic>>? delayedDashboard;

  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'warnings') {
      if (warningFailure) throw LedgerFailure.unavailable;
      return {
        'financial_revision': warningRevision,
        'as_of': '2026-01-04T00:00:00Z',
        'status': 'complete',
        'issues': [],
        'items': episodes,
      };
    }
    if (path == 'warning-preferences') {
      return {
        'financial_revision': 3,
        'preferences_revision': 0,
        'confirmed': true,
        'push_enabled': false,
        'enabled_types': ['CURRENT_BELOW_SAFE'],
      };
    }
    final result = path == 'dashboard' && delayedDashboard != null
        ? await delayedDashboard!.future
        : await super.read(path);
    return path == 'dashboard'
        ? {...result, 'safe_balance': safe, 'current_below_safe': below}
        : result;
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    if (!op.path.startsWith('push-devices/')) return super.save(op);
    operations.add(op);
    return {
      'id': op.path.split('/').last,
      'device_revision': operations.length,
      'permission': op.body['permission'],
    };
  }
}

Widget host(AmbientRepo repo, {int resume = 0, PermissionFake? permission}) =>
    MaterialApp(
      theme: hebatMaterialTheme,
      home: LedgerScreen(
        key: const ValueKey('ambient-account'),
        repository: repo,
        logout: () async {},
        resume: resume,
        pushPermissions: permission,
      ),
    );
bool badge(WidgetTester t) => t
    .widget<Badge>(find.byKey(const Key('active-warning-badge')))
    .isLabelVisible;
Future<void> press(WidgetTester t, String text) async {
  final finder = find.text(text);
  if (finder.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'denied push and warning outage cannot hide current-balance warning or block recording',
    (t) async {
      final permission = PermissionFake();
      final repo = AmbientRepo()
        ..balance = '350000.00'
        ..warningFailure = true;
      await t.pumpWidget(host(repo, permission: permission));
      await t.pumpAndSettle();
      expect(find.byType(BalanceWarning), findsOneWidget);
      expect(
        find.text('Saldo tercatat Rp350.000,00. Batas aman Rp500.000,00.'),
        findsOneWidget,
      );
      expect(badge(t), isTrue);
      expect(permission.requests, 0);
      expect(
        repo.operations.every((op) => op.path.startsWith('push-devices/')),
        isTrue,
      );
      await press(t, 'Tambah transaksi');
      expect(find.text('Tambah transaksi'), findsOneWidget);
      expect(find.byKey(const Key('transaction-amount')), findsOneWidget);
      expect(find.text('Konfirmasi simpan'), findsNothing);
    },
  );

  testWidgets(
    'banner opens the existing warning details without changing preferences',
    (t) async {
      final repo = AmbientRepo()
        ..balance = '350000.00'
        ..episodes = [
          {
            'rule': 'CURRENT_BELOW_SAFE',
            'resolved_at': null,
            'evaluation_status': 'complete',
            'basis': {
              'recorded_balance': '350000.00',
              'first_below_safe': null,
            },
          },
        ];
      await t.pumpWidget(host(repo));
      await t.pumpAndSettle();
      await press(t, 'Lihat peringatan');
      expect(find.byType(WarningsScreen), findsOneWidget);
      expect(find.text('Saldo tercatat di bawah batas aman'), findsOneWidget);
      expect(
        find.text('Peringatan tetap tampil di aplikasi walau push ditolak.'),
        findsOneWidget,
      );
      expect(repo.operations, isEmpty);
    },
  );

  for (final state in [
    (safe: null, below: true, text: 'Batas aman belum diatur'),
    (safe: '500000.00', below: false, text: 'Saldo tidak di bawah batas aman'),
    (safe: '500000.00', below: null, text: 'Status batas aman belum tersedia'),
  ]) {
    testWidgets(
      'missing/equal/unknown state ${state.text} never invents an alarm',
      (t) async {
        final repo = AmbientRepo()
          ..balance = '500000.00'
          ..safe = state.safe
          ..below = state.below;
        await t.pumpWidget(host(repo));
        await t.pumpAndSettle();
        expect(find.byType(BalanceWarning), findsNothing);
        expect(find.text(state.text), findsOneWidget);
        expect(badge(t), isFalse);
        expect(repo.operations, isEmpty);
      },
    );
  }

  testWidgets(
    'forecast badge does not claim current-balance breach and ignores stale or resolved episodes',
    (t) async {
      final repo = AmbientRepo()
        ..below = false
        ..episodes = [
          {'rule': 'FORECAST_BELOW_SAFE', 'resolved_at': null},
        ];
      await t.pumpWidget(host(repo));
      await t.pumpAndSettle();
      expect(find.byType(BalanceWarning), findsNothing);
      expect(badge(t), isTrue);
      repo.warningRevision = 2;
      await t.tap(find.byTooltip('Muat ulang'));
      await t.pumpAndSettle();
      expect(badge(t), isFalse);
      repo.warningRevision = 3;
      repo.episodes.single['resolved_at'] = '2026-01-04T00:00:00Z';
      await t.tap(find.byTooltip('Muat ulang'));
      await t.pumpAndSettle();
      expect(badge(t), isFalse);
    },
  );

  testWidgets(
    'refresh hides stale emphasis and recovery on resume clears banner and badge',
    (t) async {
      final repo = AmbientRepo()..balance = '350000.00';
      await t.pumpWidget(host(repo));
      await t.pumpAndSettle();
      final decoration =
          t
                  .widget<Container>(
                    find.byKey(const Key('balance-status-surface')),
                  )
                  .decoration
              as BoxDecoration;
      expect(decoration.gradient, balanceWarningGradient);
      repo.delayedDashboard = Completer();
      await t.tap(find.byTooltip('Muat ulang'));
      await t.pump();
      expect(find.byType(BalanceWarning), findsNothing);
      expect(badge(t), isFalse);
      expect(find.text('Saldo tidak di bawah batas aman'), findsNothing);
      repo.delayedDashboard!.complete({
        ...await DashboardRepo().read('dashboard'),
        'recorded_balance': repo.balance,
      });
      repo.delayedDashboard = null;
      await t.pumpAndSettle();
      expect(find.byType(BalanceWarning), findsOneWidget);
      repo.below = false;
      repo.balance = '600000.00';
      await t.pumpWidget(host(repo, resume: 1));
      await t.pumpAndSettle();
      expect(find.byType(BalanceWarning), findsNothing);
      expect(badge(t), isFalse);
    },
  );

  testWidgets('resume never discards a transaction being entered', (t) async {
    final repo = AmbientRepo();
    await t.pumpWidget(host(repo));
    await t.pumpAndSettle();
    await press(t, 'Tambah transaksi');
    final reads = repo.reads.length;
    await t.enterText(find.byKey(const Key('transaction-amount')), '12345');
    final entered = t
        .widget<TextField>(find.byKey(const Key('transaction-amount')))
        .controller!
        .text;
    await t.pumpWidget(host(repo, resume: 1));
    await t.pumpAndSettle();
    expect(
      t
          .widget<TextField>(find.byKey(const Key('transaction-amount')))
          .controller!
          .text,
      entered,
    );
    expect(repo.reads.length, reads);
    expect(repo.operations, isEmpty);
  });

  testWidgets(
    'negative balance warning reflows at 320px large text and announces its status',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(host(AmbientRepo()..balance = '-350000.01'));
      await t.pumpAndSettle();
      expect(find.textContaining('-Rp350.000,01. Batas aman'), findsOneWidget);
      final live = find.descendant(
        of: find.byType(BalanceWarning),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      expect(live, findsOneWidget);
      await press(t, 'Lihat peringatan');
      expect(find.byType(WarningsScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
