import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/warnings/push_permission.dart';
import 'package:hebat/features/warnings/warnings_screen.dart';

class PermissionFake implements PushPermissionGateway {
  PushPermission state = const PushPermission('denied');
  int requests = 0;
  @override
  Future<PushPermission> read() async => state;
  @override
  Future<PushPermission> request() async {
    requests++;
    return state;
  }
}

class WarningRepo implements LedgerRepository {
  final operations = <LedgerOperation>[];
  bool fail = false;
  int warningReads = 0;
  int prefRevision = 0, deviceRevision = 0;
  bool enabled = false;
  Completer<Map<String, dynamic>>? delayed;
  Map<String, dynamic> get prefs => {
    'financial_revision': 3,
    'preferences_revision': prefRevision,
    'confirmed': prefRevision > 0,
    'push_enabled': enabled,
    'enabled_types': ['CURRENT_BELOW_SAFE'],
  };
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'warning-preferences') return prefs;
    warningReads++;
    return {
      'financial_revision': 3,
      'as_of': '2026-10-26T01:00:00Z',
      'status': 'needs_review',
      'issues': ['income_coverage_missing'],
      'items': [
        {
          'id': 'synthetic-warning',
          'rule': 'CURRENT_BELOW_SAFE',
          'evaluation_status': 'complete',
          'basis': {'recorded_balance': '50.00', 'first_below_safe': null},
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    operations.add(op);
    if (fail) throw LedgerFailure.unavailable;
    if (op.path.startsWith('push-devices/')) {
      return {
        'financial_revision': 3,
        'id': op.path.split('/').last,
        'device_revision': ++deviceRevision,
        'permission': op.body['permission'],
      };
    }
    if (delayed != null) return delayed!.future;
    prefRevision++;
    enabled = op.body['push_enabled'] as bool;
    return prefs;
  }

  @override
  void close() {}
}

Future<void> tap(WidgetTester t, String label) async {
  if (find.text(label).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.text(label),
      150,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(find.text(label));
  await t.pumpAndSettle();
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'standalone warnings refresh on OS resume without a push dependency',
    (t) async {
      final repo = WarningRepo();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WarningsScreen(repository: repo, close: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      final reads = repo.warningReads;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(repo.warningReads, reads + 1);
      expect(find.text('Saldo tercatat di bawah batas aman'), findsOneWidget);
      expect(repo.operations, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'denied permission leaves warnings visible; preferences require confirmation and retry same key',
    (t) async {
      final repo = WarningRepo();
      final gateway = PermissionFake();
      final push = PushSession(repo, gateway);
      await push.sync();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WarningsScreen(repository: repo, close: () {}, push: push),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Saldo tercatat di bawah batas aman'), findsOneWidget);
      expect(
        find.text('Tinjau cakupan jadwal pemasukan 30 hari.'),
        findsOneWidget,
      );
      expect(gateway.requests, 0);
      await tap(t, 'Minta izin notifikasi');
      expect(gateway.requests, 1);
      await t.scrollUntilVisible(
        find.text('Saldo tercatat di bawah batas aman'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Saldo tercatat di bawah batas aman'), findsOneWidget);
      await tap(t, 'Aktifkan notifikasi');
      expect(
        repo.operations.where((o) => o.path == 'warning-preferences'),
        isEmpty,
      );
      await tap(t, 'Tinjau preferensi');
      repo.fail = true;
      await tap(t, 'Konfirmasi preferensi');
      final first = repo.operations.last;
      expect(
        find.text('Simpan belum terkonfirmasi. Coba konfirmasi lagi.'),
        findsOneWidget,
      );
      repo.fail = false;
      await tap(t, 'Konfirmasi preferensi');
      expect(repo.operations.last.key, first.key);
      expect(repo.enabled, isTrue);
      await t.scrollUntilVisible(
        find.text('Saldo tercatat di bawah batas aman'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Saldo tercatat di bawah batas aman'), findsOneWidget);
    },
  );

  test(
    'resume refresh reports revocation; logout removes token before closing session',
    () async {
      final repo = WarningRepo();
      final gateway = PermissionFake();
      final push = PushSession(repo, gateway);
      gateway.state = const PushPermission(
        'permitted',
        token: 'synthetic-token',
      );
      await push.sync();
      expect(repo.operations.last.body['permission'], 'permitted');
      gateway.state = const PushPermission('denied');
      await push.sync();
      expect(repo.operations.last.body['permission'], 'revoked');
      expect(repo.operations.last.body.containsKey('token'), isFalse);
      await push.revoke();
      expect(repo.operations.last.body['permission'], 'revoked');
      final count = repo.operations.length;
      await push.sync();
      expect(repo.operations.length, count);
    },
  );

  testWidgets(
    'late preference response cannot reappear after warning screen disposal',
    (t) async {
      final repo = WarningRepo();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WarningsScreen(repository: repo, close: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Tinjau preferensi');
      repo.delayed = Completer();
      await t.scrollUntilVisible(
        find.text('Konfirmasi preferensi'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text('Konfirmasi preferensi'));
      await t.tap(find.text('Konfirmasi preferensi'));
      await t.pump();
      await t.pumpWidget(const SizedBox());
      repo.delayed!.complete(repo.prefs);
      await t.pumpAndSettle();
      expect(find.text('Peringatan arus kas'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
