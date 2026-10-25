import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryStore implements SessionStore {
  String? value;
  bool failWrite = false, failClear = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String data) async {
    if (failWrite) throw Exception('private storage detail');
    value = data;
  }

  @override
  Future<void> clear() async {
    if (failClear) throw Exception('private storage detail');
    value = null;
  }
}

const config = AuthConfig(
  mode: 'firebase',
  projectId: 'synthetic-project',
  apiKey: 'public-config',
  serverClientId: 'public-oauth',
);
Map<String, String> response({
  bool refresh = false,
  String uid = 'synthetic-a',
}) => refresh
    ? {
        'user_id': uid,
        'id_token': 'synthetic-new-id',
        'refresh_token': 'synthetic-next-refresh',
        'expires_in': '3600',
      }
    : {
        'localId': uid,
        'idToken': 'synthetic-id',
        'refreshToken': 'synthetic-refresh',
        'expiresIn': '3600',
        'providerId': 'google.com',
      };
FirebaseAuthRepository repository(
  MemoryStore store,
  Future<http.Response> Function(http.Request) handler,
) => FirebaseAuthRepository(
  config: config,
  store: store,
  client: MockClient(handler),
  credential: () async => 'synthetic-google-credential',
);

void main() {
  test(
    'official exchange, memory-only ID token, secure-store restore and refresh rotation',
    () async {
      final store = MemoryStore();
      final auth = repository(store, (request) async {
        expect(request.followRedirects, false);
        expect(request.url.scheme, 'https');
        expect(request.url.host, 'identitytoolkit.googleapis.com');
        final body = jsonDecode(request.body) as Map;
        expect(Uri.splitQueryString(body['postBody'] as String), {
          'id_token': 'synthetic-google-credential',
          'providerId': 'google.com',
        });
        expect(body['returnSecureToken'], true);
        return http.Response(jsonEncode(response()), 200);
      });
      addTearDown(auth.close);
      await auth.signIn();
      expect((await auth.token()).value, 'synthetic-id');
      expect(store.value, isNot(contains('synthetic-id')));
      final restored = repository(store, (request) async {
        expect(request.url.host, 'securetoken.googleapis.com');
        expect(request.bodyFields, {
          'grant_type': 'refresh_token',
          'refresh_token': 'synthetic-refresh',
        });
        return http.Response(jsonEncode(response(refresh: true)), 200);
      });
      addTearDown(restored.close);
      await restored.restore();
      expect((await restored.token()).value, 'synthetic-new-id');
      expect(store.value, contains('synthetic-next-refresh'));
      await restored.signOut();
      expect(store.value, isNull);
      expect(restored.currentUid, isNull);
    },
  );

  test(
    'refresh cannot replace account A with B and clears persisted session',
    () async {
      final store = MemoryStore();
      var refresh = false;
      final auth = repository(
        store,
        (_) async => http.Response(
          jsonEncode(
            response(
              refresh: refresh,
              uid: refresh ? 'synthetic-b' : 'synthetic-a',
            ),
          ),
          200,
        ),
      );
      addTearDown(auth.close);
      await auth.signIn();
      refresh = true;
      await expectLater(
        auth.token(forceRefresh: true),
        throwsA(AuthFailure.changed),
      );
      expect(store.value, isNull);
      expect(auth.currentUid, isNull);
    },
  );

  test(
    'revoked refresh clears session; outage preserves retryable session',
    () async {
      for (final message in [
        'TOKEN_EXPIRED',
        'USER_DISABLED',
        'USER_NOT_FOUND',
        'INVALID_REFRESH_TOKEN',
        'TEMPORARY_UNAVAILABLE',
      ]) {
        final store = MemoryStore();
        var refresh = false;
        final auth = repository(
          store,
          (_) async => refresh
              ? http.Response(
                  jsonEncode({
                    'error': {'message': message},
                  }),
                  400,
                )
              : http.Response(jsonEncode(response()), 200),
        );
        addTearDown(auth.close);
        await auth.signIn();
        refresh = true;
        final outage = message == 'TEMPORARY_UNAVAILABLE';
        await expectLater(
          auth.token(forceRefresh: true),
          throwsA(
            outage ? AuthFailure.unavailable : AuthFailure.unauthenticated,
          ),
        );
        expect(auth.currentUid, outage ? 'synthetic-a' : isNull);
        expect(store.value != null, outage);
      }
    },
  );

  test('failed storage write cannot publish a signed-in account', () async {
    final store = MemoryStore()..failWrite = true;
    final auth = repository(
      store,
      (_) async => http.Response(jsonEncode(response()), 200),
    );
    addTearDown(auth.close);
    await expectLater(auth.signIn(), throwsA(AuthFailure.unavailable));
    expect(auth.currentUid, isNull);
    expect(store.value, isNull);
  });

  test(
    'logout storage failure blocks token reuse and permits cleanup retry',
    () async {
      final store = MemoryStore();
      final auth = repository(
        store,
        (_) async => http.Response(jsonEncode(response()), 200),
      );
      addTearDown(auth.close);
      await auth.signIn();
      store.failClear = true;
      await expectLater(auth.signOut(), throwsA(AuthFailure.unavailable));
      await expectLater(auth.token(), throwsA(AuthFailure.unauthenticated));
      store.failClear = false;
      await auth.signOut();
      expect(store.value, isNull);
      expect(auth.currentUid, isNull);
    },
  );

  test(
    'logout queued behind a pending refresh wins over its late result',
    () async {
      final store = MemoryStore();
      final pending = Completer<http.Response>();
      final started = Completer<void>();
      var refresh = false;
      final auth = repository(store, (_) async {
        if (!refresh) return http.Response(jsonEncode(response()), 200);
        started.complete();
        return pending.future;
      });
      addTearDown(auth.close);
      await auth.signIn();
      refresh = true;
      final token = auth.token(forceRefresh: true);
      await started.future;
      final logout = auth.signOut();
      pending.complete(http.Response(jsonEncode(response(refresh: true)), 200));
      await token;
      await logout;
      expect(store.value, isNull);
      expect(auth.currentUid, isNull);
    },
  );

  test('malformed and cross-project stored sessions fail closed', () async {
    for (final value in [
      'not json',
      jsonEncode({
        'project': 'another-project',
        'uid': 'synthetic-a',
        'refresh': 'synthetic',
      }),
    ]) {
      final store = MemoryStore()..value = value;
      final auth = repository(
        store,
        (_) async => throw StateError('must not contact provider'),
      );
      addTearDown(auth.close);
      await expectLater(auth.restore(), throwsA(AuthFailure.unavailable));
      expect(auth.currentUid, isNull);
      expect(store.value, isNull);
    }
  });
}
