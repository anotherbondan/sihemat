import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final fixtures =
      jsonDecode(
            File('../contracts/examples/health-v0.1.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  test(
    'HTTP and mock use the same readiness DTO and shared server fixtures',
    () async {
      for (final item in fixtures['readiness'] as List) {
        final repository = HttpHealthRepository(
          baseUrl: Uri.parse('http://localhost:8000'),
          client: MockClient((request) async {
            expect(request.url.path, '/api/v1/health/ready');
            return http.Response(
              jsonEncode(item['body']),
              item['status'] as int,
            );
          }),
        );
        final snapshot = await repository.check();
        final mock = await MockHealthRepository(snapshot: snapshot).check();
        expect(mock.ready, item['status'] == 200);
        expect(mock.postgres, snapshot.postgres);
        repository.close();
      }
    },
  );

  test(
    'rejects malformed, inconsistent and unknown dependency responses',
    () async {
      for (final body in [
        'not-json',
        '[]',
        '{}',
        '{"status":"ready","dependencies":{"postgres":"up","redis":"down"}}',
        '{"status":"ready","dependencies":{"postgres":"unknown","redis":"up"}}',
      ]) {
        final repository = HttpHealthRepository(
          baseUrl: Uri.parse('http://localhost'),
          client: MockClient((_) async => http.Response(body, 200)),
        );
        await expectLater(repository.check(), throwsA(HealthFailure.invalid));
        repository.close();
      }
    },
  );

  test('server errors, network errors and timeouts remain failures', () async {
    final base = Uri.parse('http://localhost');
    final unavailable = HttpHealthRepository(
      baseUrl: base,
      client: MockClient(
        (_) async => http.Response('private server detail', 500),
      ),
    );
    await expectLater(unavailable.check(), throwsA(HealthFailure.unavailable));
    unavailable.close();
    final offline = HttpHealthRepository(
      baseUrl: base,
      client: MockClient(
        (_) async => throw http.ClientException('private detail'),
      ),
    );
    await expectLater(offline.check(), throwsA(HealthFailure.offline));
    offline.close();
    final timeout = HttpHealthRepository(
      baseUrl: base,
      timeout: Duration.zero,
      client: MockClient((_) => Completer<http.Response>().future),
    );
    await expectLater(timeout.check(), throwsA(HealthFailure.timeout));
    timeout.close();
  });

  test('release requires HTTPS and configuration cannot carry credentials', () {
    expect(
      validateBackendUrl('https://example.invalid', release: true).scheme,
      'https',
    );
    expect(
      validateBackendUrl('http://10.0.2.2:8000', release: false).host,
      '10.0.2.2',
    );
    for (final value in [
      'http://example.invalid',
      'file:///tmp/file',
      'not-a-url',
      'https://user:secret@example.invalid',
      'https://example.invalid?secret=value',
      'https://example.invalid/path',
      'https://example.invalid#fragment',
    ]) {
      expect(
        () => validateBackendUrl(value, release: true),
        throwsFormatException,
      );
    }
  });
}
