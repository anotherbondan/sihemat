import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/ledger/effective_time.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/auth_fakes.dart';

class TestLedger implements LedgerRepository {
  final operations = <LedgerOperation>[];
  final result = Completer<Map<String, dynamic>>();
  bool fail = false;
  @override
  Future<Map<String, dynamic>> read(String path) async => path == 'onboarding'
      ? {
          'opening_at': null,
          'financial_revision': 0,
          'timezone': 'Asia/Jakarta',
        }
      : {'items': [], 'next_cursor': null};
  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    operations.add(operation);
    if (fail) throw LedgerFailure.unavailable;
    return result.future;
  }

  @override
  void close() {}
}

void main() {
  testWidgets(
    'account switch clears review and discards a late financial response',
    (tester) async {
      final auth = TestAuth(uid: 'a');
      final repository = TestLedger();
      await tester.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repository,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '12345.00');
      tester
              .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
              .controller
              .text =
          '2026-01-01T00:00:00Z';
      await tester.scrollUntilVisible(
        find.text('Tinjau'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tinjau'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Konfirmasi simpan'));
      await tester.pump();
      auth.switchTo('b');
      await tester.pumpAndSettle();
      expect(find.text('Tinjau: Rp12.345,00'), findsNothing);
      expect(find.text('Konfirmasi simpan'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      repository.result.complete({'financial_revision': 1});
      await tester.pumpAndSettle();
      expect(find.text('Tinjau: Rp12.345,00'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );

  test('malformed success cannot resolve an uncertain save', () async {
    final auth = TestAuth(uid: 'a');
    final repository = HttpLedgerRepository(
      baseUrl: Uri.parse('http://localhost'),
      auth: auth,
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    await expectLater(
      repository.save(LedgerOperation('POST', 'transactions', {})),
      throwsA(LedgerFailure.unavailable),
    );
    repository.close();
    await auth.dispose();
  });
  test('format exact decimal strings including negative and large values', () {
    final fixture =
        jsonDecode(
              File('../contracts/examples/ledger-v0.1.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    expect(
      formatIdr(fixture['expected']['recorded_balance'] as String),
      fixture['expected']['formatted_idr'],
    );
    expect(formatIdr('1475000.00'), 'Rp1.475.000,00');
    expect(
      formatIdr('-999999999999999999.99'),
      '-Rp999.999.999.999.999.999,99',
    );
  });

  testWidgets(
    'review is required, double tap is blocked, uncertain retry retains operation',
    (tester) async {
      final repository = TestLedger()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: LedgerScreen(repository: repository, logout: () async {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '1000000.00');
      tester
              .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
              .controller
              .text =
          '2026-01-01T00:00:00Z';
      expect(repository.operations, isEmpty);
      await tester.ensureVisible(find.text('Tinjau'));
      await tester.tap(find.text('Tinjau'));
      await tester.pumpAndSettle();
      expect(find.text('Tinjau: Rp1.000.000,00'), findsOneWidget);
      await tester.tap(find.text('Konfirmasi simpan'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Status simpan belum diketahui'),
        findsOneWidget,
      );
      repository.fail = false;
      await tester.tap(find.text('Konfirmasi simpan'));
      await tester.pump();
      await tester.tap(find.text('Konfirmasi simpan'));
      await tester.pump();
      expect(repository.operations.length, 2);
      expect(
        identical(repository.operations[0], repository.operations[1]),
        isTrue,
      );
      repository.result.completeError(LedgerFailure.stale);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Muat ulang lalu tinjau kembali'),
        findsOneWidget,
      );
      expect(find.text('Konfirmasi simpan'), findsNothing);
    },
  );

  test('late response from previous account is discarded', () async {
    final auth = TestAuth(uid: 'a');
    final received = Completer<void>();
    final response = Completer<http.Response>();
    final repository = HttpLedgerRepository(
      baseUrl: Uri.parse('http://localhost'),
      auth: auth,
      client: MockClient((_) {
        received.complete();
        return response.future;
      }),
    );
    final future = repository.read('onboarding');
    await received.future;
    auth.switchTo('b');
    response.complete(http.Response('{}', 200));
    await expectLater(future, throwsA(LedgerFailure.changed));
    repository.close();
    await auth.dispose();
  });

  test('HTTP retry uses same key/body and refreshes 401 once', () async {
    final auth = TestAuth(uid: 'a');
    final requests = <http.Request>[];
    final repository = HttpLedgerRepository(
      baseUrl: Uri.parse('http://localhost'),
      auth: auth,
      client: MockClient((r) async {
        requests.add(r);
        return http.Response(
          '{"financial_revision":1,"transaction":{}}',
          requests.length == 1 ? 401 : 200,
        );
      }),
    );
    final op = LedgerOperation('POST', 'transactions', {'amount': '1.00'});
    await repository.save(op);
    expect(requests.length, 2);
    expect(
      requests.first.headers['Idempotency-Key'],
      requests.last.headers['Idempotency-Key'],
    );
    expect(requests.first.body, requests.last.body);
    expect(auth.refreshes, [false, true]);
    repository.close();
    await auth.dispose();
  });

  test('assistant gets a bounded timeout for two model attempts', () async {
    final auth = TestAuth(uid: 'a');
    final repo = HttpLedgerRepository(
      baseUrl: Uri.parse('https://example.test'),
      auth: auth,
      timeout: const Duration(milliseconds: 1),
      assistantTimeout: const Duration(seconds: 1),
      client: MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response('{"financial_revision":1,"messages":[]}', 200);
      }),
    );
    final op = LedgerOperation('POST', 'conversations/synthetic/messages', {
      'text': 'synthetic',
    });
    expect((await repo.save(op))['messages'], isEmpty);
    await expectLater(
      repo.read('conversations'),
      throwsA(LedgerFailure.unavailable),
    );
    repo.close();
    await auth.dispose();
  });
}
