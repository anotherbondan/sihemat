import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum DependencyStatus { up, down }

class HealthSnapshot {
  const HealthSnapshot({required this.postgres, required this.redis});

  final DependencyStatus postgres;
  final DependencyStatus redis;

  bool get ready =>
      postgres == DependencyStatus.up && redis == DependencyStatus.up;

  factory HealthSnapshot.fromJson(Map<String, dynamic> json) {
    final dependencies = json['dependencies'];
    if (dependencies is! Map<String, dynamic>) {
      throw const FormatException('Invalid health response');
    }
    DependencyStatus parse(Object? value) => switch (value) {
      'up' => DependencyStatus.up,
      'down' => DependencyStatus.down,
      _ => throw const FormatException('Invalid dependency status'),
    };
    final result = HealthSnapshot(
      postgres: parse(dependencies['postgres']),
      redis: parse(dependencies['redis']),
    );
    if (json['status'] != (result.ready ? 'ready' : 'not_ready')) {
      throw const FormatException('Inconsistent health response');
    }
    return result;
  }
}

enum HealthFailure implements Exception {
  offline,
  timeout,
  unavailable,
  invalid,
}

abstract interface class HealthRepository {
  Future<HealthSnapshot> check();
  void close();
}

Uri validateBackendUrl(String value, {required bool release}) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !{'http', 'https'}.contains(uri.scheme) ||
      (release && uri.scheme != 'https') ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    throw const FormatException('Invalid backend URL');
  }
  return uri;
}

class HttpHealthRepository implements HealthRepository {
  HttpHealthRepository({
    required this.baseUrl,
    required http.Client client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client;

  factory HttpHealthRepository.fromEnvironment() => HttpHealthRepository(
    baseUrl: validateBackendUrl(
      const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://10.0.2.2:8000',
      ),
      release: kReleaseMode,
    ),
    client: http.Client(),
  );

  final Uri baseUrl;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<HealthSnapshot> check() async {
    try {
      final response = await _client
          .get(baseUrl.resolve('/api/v1/health/ready'))
          .timeout(timeout);
      if (response.statusCode != 200 && response.statusCode != 503) {
        throw HealthFailure.unavailable;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) throw HealthFailure.invalid;
      final result = HealthSnapshot.fromJson(decoded);
      if ((response.statusCode == 200) != result.ready) {
        throw HealthFailure.invalid;
      }
      return result;
    } on TimeoutException {
      throw HealthFailure.timeout;
    } on http.ClientException {
      throw HealthFailure.offline;
    } on FormatException {
      throw HealthFailure.invalid;
    }
  }

  @override
  void close() => _client.close();
}

/// Fixed synthetic fixture; tests/development injection only, never the default.
class MockHealthRepository implements HealthRepository {
  MockHealthRepository({
    this.snapshot = const HealthSnapshot(
      postgres: DependencyStatus.up,
      redis: DependencyStatus.up,
    ),
  });

  final HealthSnapshot snapshot;

  @override
  Future<HealthSnapshot> check() async => snapshot;

  @override
  void close() {}
}
