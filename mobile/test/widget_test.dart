import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/health/health_repository.dart';

class ControlledRepository implements HealthRepository {
  Completer<HealthSnapshot> pending = Completer<HealthSnapshot>();
  int calls = 0;
  bool closed = false;

  @override
  Future<HealthSnapshot> check() {
    calls++;
    return pending.future;
  }

  @override
  void close() => closed = true;
}

void main() {
  testWidgets('loading disables retry; success shows dependency status', (
    tester,
  ) async {
    final repository = ControlledRepository();
    await tester.pumpWidget(HebatApp(repository: repository));
    await tester.pump();
    expect(find.text('Memeriksa koneksi backend…'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(repository.calls, 1);
    repository.pending.complete(
      const HealthSnapshot(
        postgres: DependencyStatus.up,
        redis: DependencyStatus.up,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Backend siap digunakan'), findsOneWidget);
    expect(find.text('Database: Terhubung'), findsOneWidget);
  });

  testWidgets('offline then retry recovers without showing old success', (
    tester,
  ) async {
    final repository = ControlledRepository();
    await tester.pumpWidget(HebatApp(repository: repository));
    repository.pending.completeError(HealthFailure.offline);
    await tester.pumpAndSettle();
    expect(find.textContaining('Tidak terhubung.'), findsOneWidget);
    repository.pending = Completer<HealthSnapshot>();
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    expect(repository.calls, 2);
    repository.pending.complete(
      const HealthSnapshot(
        postgres: DependencyStatus.up,
        redis: DependencyStatus.up,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Backend siap digunakan'), findsOneWidget);
    repository.pending = Completer<HealthSnapshot>();
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    expect(find.text('Backend siap digunakan'), findsNothing);
    repository.pending.completeError(HealthFailure.unavailable);
    await tester.pumpAndSettle();
    expect(find.textContaining('Layanan sementara'), findsOneWidget);
  });

  testWidgets('unready dependencies are visible with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      HebatApp(
        repository: MockHealthRepository(
          snapshot: const HealthSnapshot(
            postgres: DependencyStatus.down,
            redis: DependencyStatus.up,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Backend belum siap'), findsOneWidget);
    expect(find.text('Database: Tidak tersedia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing app closes client and ignores late result', (
    tester,
  ) async {
    final repository = ControlledRepository();
    await tester.pumpWidget(HebatApp(repository: repository));
    await tester.pumpWidget(const SizedBox());
    expect(repository.closed, isTrue);
    repository.pending.completeError(HealthFailure.timeout);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
