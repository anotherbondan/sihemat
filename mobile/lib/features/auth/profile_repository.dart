import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_repository.dart';

class AccountProfile {
  const AccountProfile({
    required this.timezone,
    required this.financialRevision,
    required this.onboardingComplete,
  });
  final String timezone;
  final int financialRevision;
  final bool onboardingComplete;
  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    final timezone = json['timezone'];
    final revision = json['financial_revision'];
    final onboarding = json['onboarding_complete'];
    if (timezone is! String ||
        timezone.isEmpty ||
        revision is! int ||
        revision < 0 ||
        onboarding is! bool) {
      throw const FormatException('Invalid profile');
    }
    return AccountProfile(
      timezone: timezone,
      financialRevision: revision,
      onboardingComplete: onboarding,
    );
  }
}

abstract interface class ProfileRepository {
  Future<AccountProfile> load();
  void close();
}

class HttpProfileRepository implements ProfileRepository {
  HttpProfileRepository({
    required this.baseUrl,
    required this.auth,
    required http.Client client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client;
  final Uri baseUrl;
  final AuthRepository auth;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<AccountProfile> load() async {
    final uid = auth.currentUid;
    if (uid == null) throw AuthFailure.unauthenticated;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final token = await auth.token(forceRefresh: attempt == 1);
        if (token.uid != uid || auth.currentUid != uid) {
          throw AuthFailure.changed;
        }
        final request = http.Request('GET', baseUrl.resolve('/api/v1/profile'))
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer ${token.value}';
        final response = await (() async {
          final stream = await _client.send(request);
          return http.Response.fromStream(stream);
        })().timeout(timeout);
        if (auth.currentUid != uid) throw AuthFailure.changed;
        if (response.statusCode == 401 && attempt == 0) continue;
        if (response.statusCode == 401) throw AuthFailure.unauthenticated;
        if (response.statusCode == 403) throw AuthFailure.forbidden;
        if (response.statusCode != 200) throw AuthFailure.unavailable;
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) throw AuthFailure.invalid;
        return AccountProfile.fromJson(data);
      }
      throw AuthFailure.unauthenticated;
    } on TimeoutException {
      throw AuthFailure.unavailable;
    } on http.ClientException {
      throw AuthFailure.unavailable;
    } on FormatException {
      throw AuthFailure.invalid;
    }
  }

  @override
  void close() => _client.close();
}
