import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../auth/auth_repository.dart';
import '../assistant/draft.dart';

enum LedgerFailure {
  stale,
  invalid,
  unavailable,
  changed,
  unauthorized,
  accessDenied,
  consentRequired,
  notFound,
}

class LedgerOperation {
  LedgerOperation(this.method, this.path, Map<String, dynamic> body)
    : body = Map.unmodifiable(body),
      key = List.generate(
        24,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
  final String method;
  final String path;
  final Map<String, dynamic> body;
  final String key;
  LedgerOperation.restore(
    this.method,
    this.path,
    Map<String, dynamic> body,
    this.key,
  ) : body = Map.unmodifiable(body);
}

abstract interface class LedgerRepository {
  Future<Map<String, dynamic>> read(String path);
  Future<Map<String, dynamic>> save(LedgerOperation operation);
  void close();
}

/// A disposed route cannot start an operation under a newer account's token.
class SessionLedgerRepository implements LedgerRepository {
  SessionLedgerRepository(
    this.delegate,
    this.auth,
    this.uid, {
    this.onConsentRequired,
  });
  final LedgerRepository delegate;
  final AuthRepository auth;
  final String uid;
  final void Function()? onConsentRequired;
  bool _closed = false;
  void _check() {
    if (_closed || auth.currentUid != uid) throw LedgerFailure.changed;
  }

  @override
  Future<Map<String, dynamic>> read(String path) async {
    _check();
    try {
      final result = await delegate.read(path);
      _check();
      return result;
    } on LedgerFailure catch (failure) {
      _check();
      if (failure == LedgerFailure.consentRequired) onConsentRequired?.call();
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    _check();
    try {
      final result = await delegate.save(operation);
      _check();
      return result;
    } on LedgerFailure catch (failure) {
      _check();
      if (failure == LedgerFailure.consentRequired) onConsentRequired?.call();
      rethrow;
    }
  }

  @override
  void close() {
    _closed = true;
  } // The app owns the underlying HTTP client.
}

class HttpLedgerRepository implements LedgerRepository {
  HttpLedgerRepository({
    required this.baseUrl,
    required this.auth,
    required this.client,
    this.timeout = const Duration(seconds: 12),
    this.assistantTimeout = const Duration(seconds: 25),
  });
  final Uri baseUrl;
  final AuthRepository auth;
  final http.Client client;
  final Duration timeout;
  final Duration assistantTimeout;
  @override
  Future<Map<String, dynamic>> read(String path) => _request('GET', path, null);
  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) =>
      _request(operation.method, operation.path, operation);

  Future<Map<String, dynamic>> _request(
    String method,
    String path,
    LedgerOperation? op,
  ) async {
    final uid = auth.currentUid;
    if (uid == null) throw LedgerFailure.unauthorized;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final token = await auth.token(forceRefresh: attempt == 1);
        if (token.uid != uid || auth.currentUid != uid) {
          throw LedgerFailure.changed;
        }
        final request = http.Request(method, baseUrl.resolve('/api/v1/$path'))
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer ${token.value}';
        if (op != null) {
          request.headers['Idempotency-Key'] = op.key;
          if (method != 'DELETE') {
            request.headers['Content-Type'] = 'application/json';
            request.body = jsonEncode(op.body);
          }
        }
        final response =
            await (() async => http.Response.fromStream(
              await client.send(request),
            ))().timeout(
              method == 'POST' &&
                      path.startsWith('conversations/') &&
                      path.endsWith('/messages')
                  ? assistantTimeout
                  : timeout,
            );
        if (auth.currentUid != uid) throw LedgerFailure.changed;
        if (response.statusCode == 401 && attempt == 0) continue;
        if (response.statusCode == 409) throw LedgerFailure.stale;
        if (method == 'GET' && response.statusCode == 404) {
          throw LedgerFailure.notFound;
        }
        if (response.statusCode == 422) throw LedgerFailure.invalid;
        if (response.statusCode == 403) {
          final denied = jsonDecode(response.body);
          if (denied is Map<String, dynamic> &&
              denied['error'] is Map &&
              denied['error']['code'] == 'PILOT_ACCESS_DENIED') {
            throw LedgerFailure.accessDenied;
          }
          if (denied is Map<String, dynamic> &&
              denied['error'] is Map &&
              denied['error']['code'] == 'CONSENT_REQUIRED') {
            throw LedgerFailure.consentRequired;
          }
        }
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw LedgerFailure.unauthorized;
        }
        if (response.statusCode != 200) throw LedgerFailure.unavailable;
        final data = jsonDecode(response.body);
        if (path == 'consent' ||
            path == 'session/logout' ||
            path.startsWith('account?')) {
          if (data is! Map<String, dynamic>) throw LedgerFailure.unavailable;
          if (path == 'session/logout' && data['revoked'] != true) {
            throw LedgerFailure.unavailable;
          }
          return data;
        }
        if (data is! Map<String, dynamic> ||
            data['financial_revision'] is! int ||
            (data['financial_revision'] as int) < 0) {
          throw LedgerFailure.unavailable;
        }
        if (op != null &&
            (path == 'onboarding' ||
                path.startsWith('transactions') &&
                    !path.endsWith('/allocations'))) {
          final field = method == 'DELETE'
              ? 'deleted_id'
              : path == 'onboarding'
              ? 'onboarding'
              : 'transaction';
          if (method == 'DELETE'
              ? data[field] is! String
              : data[field] is! Map<String, dynamic>) {
            throw LedgerFailure.unavailable;
          }
        }
        if (op != null) {
          final valid = switch (path.split('?').first) {
            'projections' =>
              data['timeline'] is List &&
                  data['status'] is String &&
                  data['as_of'] is String,
            'simulations' =>
              data['baseline'] is Map<String, dynamic> &&
                  data['scenario'] is Map<String, dynamic> &&
                  data['ending_delta'] is String,
            'planning-status' => data['planning'] is Map<String, dynamic>,
            'conversations' => data['conversation'] is Map<String, dynamic>,
            'transaction-drafts' =>
              data['conversation'] is Map<String, dynamic> &&
                  data['drafts'] is List &&
                  data['messages'] is List,
            _ =>
              path.startsWith('transaction-drafts/')
                  ? path.endsWith('/confirm')
                        ? data['transaction'] is Map<String, dynamic>
                        : data['draft'] is Map<String, dynamic>
                  : path.startsWith('conversations/')
                  ? method == 'DELETE'
                        ? data['deleted_id'] is String
                        : data['messages'] is List
                  : path.endsWith('/allocations')
                  ? data['allocations'] is List
                  : path.contains('/occurrences/')
                  ? data['occurrence'] is Map<String, dynamic>
                  : path.startsWith('schedules')
                  ? method == 'DELETE'
                        ? data['deleted_id'] is String
                        : data['schedule'] is Map<String, dynamic>
                  : true,
          };
          if (!valid) throw LedgerFailure.unavailable;
        }
        if (data['draft'] is Map<String, dynamic>) {
          DraftView.fromJson(data['draft'] as Map<String, dynamic>);
        }
        if (data['drafts'] is List) {
          for (final d in data['drafts'] as List) {
            if (d is! Map<String, dynamic>) {
              throw const FormatException('Invalid draft');
            }
            DraftView.fromJson(d);
          }
        }
        return data;
      }
      throw LedgerFailure.unauthorized;
    } on AuthFailure catch (failure) {
      throw switch (failure) {
        AuthFailure.unauthenticated => LedgerFailure.unauthorized,
        AuthFailure.forbidden => LedgerFailure.accessDenied,
        AuthFailure.changed => LedgerFailure.changed,
        _ => LedgerFailure.unavailable,
      };
    } on TimeoutException {
      throw LedgerFailure.unavailable;
    } on http.ClientException {
      throw LedgerFailure.unavailable;
    } on FormatException {
      throw LedgerFailure.unavailable;
    }
  }

  @override
  void close() => client.close();
}

/// Exact input representation only: no floating point, grouping guesses or rounding.
String? canonicalMoneyInput(String input) {
  final value = input.trim();
  if (!RegExp(r'^-?(0|[1-9][0-9]{0,17})(\.[0-9]{1,2})?$').hasMatch(value)) {
    return null;
  }
  final parts = value.split('.');
  return '${parts.first}.${parts.length == 1 ? '00' : parts[1].padRight(2, '0')}';
}

/// Positive IDR entry, including explicit Indonesian grouping, without rounding.
String? positiveIdrInput(String input) {
  var text = input.trim();
  if (RegExp(r'^[1-9][0-9]{0,2}(\.[0-9]{3})+(,[0-9]{1,2})?$').hasMatch(text)) {
    text = text.replaceAll('.', '').replaceFirst(',', '.');
  } else {
    text = text.replaceFirst(',', '.');
  }
  final value = canonicalMoneyInput(text);
  return value == null || value.startsWith('-') || value == '0.00'
      ? null
      : value;
}

String formatIdr(String amount) {
  final parts = amount.split('.');
  final digits = parts.first.replaceAll('-', '');
  final grouped = digits.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return '${parts.first.startsWith('-') ? '-' : ''}Rp$grouped,${parts.length > 1 ? parts[1] : '00'}';
}
