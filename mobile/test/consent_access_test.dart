import 'package:hebat/ui/panels.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/auth/consent_gate.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/auth_fakes.dart';

void main() {
  for (final scenario in [
    (403, 'PILOT_ACCESS_DENIED', 'Akun ini belum memiliki akses.'),
    (401, 'UNAUTHENTICATED', 'Sesi login berakhir atau berubah.'),
    (503, 'AUTH_UNAVAILABLE', 'Pemberitahuan belum dapat dimuat.'),
  ]) {
    testWidgets(
      'consent explains ${scenario.$2} without opening financial routes',
      (t) async {
        final auth = TestAuth(uid: 'synthetic-new-user');
        final writes = <String>[];
        var exited = false;
        final repo = HttpLedgerRepository(
          baseUrl: Uri.parse('https://synthetic.invalid'),
          auth: auth,
          client: MockClient((request) async {
            if (request.method != 'GET') writes.add(request.method);
            return http.Response(
              jsonEncode({
                'error': {'code': scenario.$2},
              }),
              scenario.$1,
            );
          }),
        );
        await t.pumpWidget(
          MaterialApp(
            home: ConsentGate(
              repository: repo,
              logout: () async {
                exited = true;
              },
              child: const Text('Financial screen'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.textContaining(scenario.$3), findsOneWidget);
        expect(find.text('Financial screen'), findsNothing);
        expect(find.text('Konfirmasi persetujuan'), findsNothing);
        expect(writes, isEmpty);
        if (scenario.$1 == 401) expect(auth.refreshes, [false, true]);
        await t.tap(find.text('Keluar tanpa melanjutkan'));
        await t.pumpAndSettle();
        expect(exited, isTrue);
        await t.pumpWidget(const SizedBox());
        repo.close();
        await auth.dispose();
      },
    );
  }

  testWidgets('new user retries notice but still must explicitly accept it', (
    t,
  ) async {
    final auth = TestAuth(uid: 'synthetic-new-user');
    var ready = false;
    var accepted = false;
    var posts = 0;
    final repo = HttpLedgerRepository(
      baseUrl: Uri.parse('https://synthetic.invalid'),
      auth: auth,
      client: MockClient((request) async {
        if (!ready) return http.Response('{}', 503);
        expect(request.url.path, '/api/v1/consent');
        if (request.method == 'POST') {
          posts++;
          expect(jsonDecode(request.body), {
            'version': 'synthetic-v1',
            'accepted': true,
          });
          accepted = true;
        }
        return http.Response(
          jsonEncode({
            'version': 'synthetic-v1',
            'notice': 'Synthetic notice',
            'contact': 'Synthetic researcher',
            'research_material_retention': 'Synthetic policy',
            'operational_retention': 'Synthetic policy',
            'required': true,
            'accepted': accepted,
          }),
          200,
        );
      }),
    );
    await t.pumpWidget(
      MaterialApp(
        home: ConsentGate(
          repository: repo,
          logout: () async {},
          child: const Text('Financial screen'),
        ),
      ),
    );
    await t.pumpAndSettle();
    ready = true;
    await t.tap(find.byTooltip('Muat ulang pemberitahuan'));
    await t.pumpAndSettle();
    expect(find.text('Synthetic notice'), findsOneWidget);
    expect(find.text('Financial screen'), findsNothing);
    expect(posts, 0);
    expect(
      t
          .widget<UiButton>(
            find.widgetWithText(UiButton, 'Konfirmasi persetujuan'),
          )
          .onPressed,
      isNull,
    );
    await t.tap(find.byType(CheckboxListTile));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Konfirmasi persetujuan'));
    await t.tap(find.text('Konfirmasi persetujuan'));
    await t.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('Financial screen'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    repo.close();
    await auth.dispose();
  });
}
