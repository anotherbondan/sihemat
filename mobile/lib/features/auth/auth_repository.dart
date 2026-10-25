import 'dart:async';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

enum AuthFailure implements Exception {
  cancelled,
  unavailable,
  unauthenticated,
  forbidden,
  changed,
  invalid,
}

class SessionUser {
  const SessionUser(this.uid);
  final String uid;
}

class SessionToken {
  const SessionToken(this.uid, this.value);
  final String uid;
  final String value;
  // Deliberately no toString containing credentials.
}

abstract interface class AuthRepository {
  Stream<SessionUser?> get changes;
  String? get currentUid;
  bool get canSignIn;
  Future<void> signIn();
  Future<void> signOut();
  Future<SessionToken> token({bool forceRefresh = false});
}

class UnavailableAuthRepository implements AuthRepository {
  @override
  Stream<SessionUser?> get changes => Stream.value(null);
  @override
  String? get currentUid => null;
  @override
  bool get canSignIn => false;
  @override
  Future<void> signIn() async => throw AuthFailure.unavailable;
  @override
  Future<void> signOut() async {}
  @override
  Future<SessionToken> token({bool forceRefresh = false}) async =>
      throw AuthFailure.unauthenticated;
}

class AuthConfig {
  const AuthConfig({
    required this.mode,
    required this.projectId,
    required this.apiKey,
    this.serverClientId = '',
    this.iosClientId = '',
  });
  factory AuthConfig.environment() => const AuthConfig(
    mode: String.fromEnvironment('AUTH_MODE', defaultValue: 'disabled'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    serverClientId: String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
    iosClientId: String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
  );
  final String mode, projectId, apiKey, serverClientId, iosClientId;

  void validate({required bool release}) {
    if (mode == 'disabled') return;
    if (!{'firebase', 'emulator'}.contains(mode) ||
        [projectId, apiKey].any((value) => value.isEmpty) ||
        (mode == 'firebase' && serverClientId.isEmpty) ||
        (mode == 'emulator' && (release || !projectId.startsWith('demo-')))) {
      throw const FormatException('Invalid authentication configuration');
    }
  }
}

/// Only refresh credentials persist, encrypted by the platform storage plugin.
abstract interface class SessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  const SecureSessionStore(this.key);
  final String key;
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  @override
  Future<String?> read() => _storage.read(key: key);
  @override
  Future<void> write(String value) => _storage.write(key: key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: key);
}

/// Firebase's documented REST exchange avoids native SDK token persistence in
/// ordinary preferences. Backend Admin SDK remains the identity authority.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required AuthConfig config,
    required http.Client client,
    required SessionStore store,
    required Future<String> Function() credential,
    Future<void> Function()? googleSignOut,
    this.canSignIn = true,
  }) : _config = config,
       _client = client,
       _store = store,
       _credential = credential,
       _googleSignOut = googleSignOut {
    config.validate(release: kReleaseMode);
  }
  final AuthConfig _config;
  final http.Client _client;
  final SessionStore _store;
  final Future<String> Function() _credential;
  final Future<void> Function()? _googleSignOut;
  final _events = StreamController<SessionUser?>.broadcast();
  Future<void> _pending = Future.value();
  String? _uid, _refresh, _id;
  DateTime _expires = DateTime.fromMillisecondsSinceEpoch(0);
  @override
  final bool canSignIn;

  // Serialize sign-in, refresh, restore and logout so a late refresh cannot
  // resurrect an old owner or persist credentials after logout.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  static Future<AuthRepository> fromEnvironment() async {
    final config = AuthConfig.environment();
    config.validate(release: kReleaseMode);
    if (config.mode == 'disabled') return UnavailableAuthRepository();
    if (config.mode == 'firebase') {
      await GoogleSignIn.instance.initialize(
        clientId: config.iosClientId.isEmpty ? null : config.iosClientId,
        serverClientId: config.serverClientId,
      );
    }
    final repository = FirebaseAuthRepository(
      config: config,
      client: http.Client(),
      store: SecureSessionStore(
        'hebat.auth.v1.${config.mode}.${config.projectId}',
      ),
      canSignIn: config.mode == 'firebase',
      credential: () async {
        // Normal emulator entry cannot manufacture a synthetic identity.
        if (config.mode != 'firebase') throw AuthFailure.unavailable;
        final user = await GoogleSignIn.instance.authenticate();
        final value = user.authentication.idToken;
        if (value == null || value.isEmpty) throw AuthFailure.unavailable;
        return value;
      },
      googleSignOut: config.mode == 'firebase'
          ? () async {
              await GoogleSignIn.instance.signOut();
            }
          : null,
    );
    try {
      await repository.restore();
      return repository;
    } catch (_) {
      repository.close();
      rethrow;
    }
  }

  Future<void> restore() => _exclusive(() async {
    try {
      final stored = await _store.read();
      if (stored == null) return;
      final data = jsonDecode(stored);
      if (data is! Map<String, dynamic> ||
          data['project'] != _config.projectId) {
        throw AuthFailure.invalid;
      }
      _uid = _text(data, 'uid');
      _refresh = _text(data, 'refresh');
      _id = null;
      _events.add(SessionUser(_uid!));
    } catch (_) {
      _uid = _refresh = _id = null;
      await _store.clear();
      throw AuthFailure.unavailable;
    }
  });

  @override
  Stream<SessionUser?> get changes async* {
    yield _uid == null ? null : SessionUser(_uid!);
    yield* _events.stream;
  }

  @override
  String? get currentUid => _uid;

  Uri _endpoint({required bool refresh}) {
    final host = refresh
        ? 'securetoken.googleapis.com'
        : 'identitytoolkit.googleapis.com';
    final path = refresh ? 'v1/token' : 'v1/accounts:signInWithIdp';
    return _config.mode == 'emulator'
        ? Uri.http('10.0.2.2:9099', '$host/$path', {'key': _config.apiKey})
        : Uri.https(host, path, {'key': _config.apiKey});
  }

  Future<Map<String, dynamic>> _exchange({
    required bool refresh,
    required String value,
  }) async {
    try {
      final request = http.Request('POST', _endpoint(refresh: refresh))
        ..followRedirects = false;
      if (refresh) {
        request.bodyFields = {
          'grant_type': 'refresh_token',
          'refresh_token': value,
        };
      } else {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode({
          'postBody': Uri(
            queryParameters: {'id_token': value, 'providerId': 'google.com'},
          ).query,
          'requestUri': 'http://localhost',
          'returnSecureToken': true,
        });
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body);
      if (response.statusCode != 200) {
        final code = data is Map ? data['error'] : null;
        final message = code is Map ? code['message'] : null;
        if (refresh &&
            {
              'TOKEN_EXPIRED',
              'USER_DISABLED',
              'USER_NOT_FOUND',
              'INVALID_REFRESH_TOKEN',
            }.contains(message)) {
          throw AuthFailure.unauthenticated;
        }
        throw AuthFailure.unavailable;
      }
      if (data is! Map<String, dynamic>) throw AuthFailure.invalid;
      return data;
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  }

  static String _text(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String || value.isEmpty) throw AuthFailure.invalid;
    return value;
  }

  Future<void> _accept(
    Map<String, dynamic> data, {
    required bool refresh,
  }) async {
    final uid = _text(data, refresh ? 'user_id' : 'localId');
    if (refresh && uid != _uid) throw AuthFailure.changed;
    if (!refresh && data['providerId'] != 'google.com') {
      throw AuthFailure.invalid;
    }
    final id = _text(data, refresh ? 'id_token' : 'idToken');
    final next = _text(data, refresh ? 'refresh_token' : 'refreshToken');
    final seconds = int.tryParse(
      _text(data, refresh ? 'expires_in' : 'expiresIn'),
    );
    if (uid.length > 128 || seconds == null || seconds < 1 || seconds > 86400) {
      throw AuthFailure.invalid;
    }
    // Publish only after persistence succeeds; ID token stays in memory only.
    await _store.write(
      jsonEncode({'project': _config.projectId, 'uid': uid, 'refresh': next}),
    );
    _uid = uid;
    _refresh = next;
    _id = id;
    _expires = DateTime.now().add(Duration(seconds: seconds - 30));
  }

  @override
  Future<void> signIn() => _exclusive(() async {
    if (!canSignIn) throw AuthFailure.unavailable;
    try {
      final credential = await _credential();
      await _accept(
        await _exchange(refresh: false, value: credential),
        refresh: false,
      );
      _events.add(SessionUser(_uid!));
    } on GoogleSignInException catch (error) {
      throw error.code == GoogleSignInExceptionCode.canceled
          ? AuthFailure.cancelled
          : AuthFailure.unavailable;
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  });

  @override
  Future<SessionToken> token({bool forceRefresh = false}) =>
      _exclusive(() async {
        if (_uid == null || _refresh == null) throw AuthFailure.unauthenticated;
        if (forceRefresh || _id == null || DateTime.now().isAfter(_expires)) {
          try {
            await _accept(
              await _exchange(refresh: true, value: _refresh!),
              refresh: true,
            );
          } on AuthFailure catch (error) {
            if (error == AuthFailure.unauthenticated ||
                error == AuthFailure.changed) {
              await _clear();
            }
            rethrow;
          } catch (_) {
            throw AuthFailure.unavailable;
          }
        }
        return SessionToken(_uid!, _id!);
      });

  Future<void> _clear() async {
    _refresh = _id = null;
    try {
      await _store.clear();
      _uid = null;
      _events.add(null);
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  }

  @override
  Future<void> signOut() => _exclusive(() async {
    await _clear();
    try {
      await _googleSignOut?.call();
    } catch (_) {
      throw AuthFailure.unavailable;
    }
  });

  void close() {
    _client.close();
    _events.close();
  }
}
