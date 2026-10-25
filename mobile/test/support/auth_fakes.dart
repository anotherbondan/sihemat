import 'dart:async';

import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';

class TestAuth implements AuthRepository {
  TestAuth({String? uid, this.canSignIn = true}) : _uid = uid;
  String? _uid;
  final _controller = StreamController<SessionUser?>.broadcast();
  Object? signInError;
  Object? signOutError;
  int signInCalls = 0;
  final refreshes = <bool>[];
  @override
  final bool canSignIn;
  @override
  String? get currentUid => _uid;
  @override
  Stream<SessionUser?> get changes async* {
    yield _uid == null ? null : SessionUser(_uid!);
    yield* _controller.stream;
  }

  void switchTo(String? uid) {
    _uid = uid;
    _controller.add(uid == null ? null : SessionUser(uid));
  }

  @override
  Future<void> signIn() async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    switchTo('synthetic-a');
  }

  @override
  Future<void> signOut() async {
    if (signOutError != null) throw signOutError!;
    switchTo(null);
  }

  @override
  Future<SessionToken> token({bool forceRefresh = false}) async {
    refreshes.add(forceRefresh);
    if (_uid == null) throw AuthFailure.unauthenticated;
    return SessionToken(_uid!, '${forceRefresh ? "fresh" : "initial"}-$_uid');
  }

  Future<void> dispose() => _controller.close();
}

class TestProfiles implements ProfileRepository {
  TestProfiles(this.auth);
  final TestAuth auth;
  final pending = <String, Completer<AccountProfile>>{};
  final loaded = <String>[];
  @override
  Future<AccountProfile> load() async {
    final uid = auth.currentUid!;
    loaded.add(uid);
    if (pending.containsKey(uid)) return pending[uid]!.future;
    return AccountProfile(
      timezone: uid == 'synthetic-a' ? 'UTC' : 'Asia/Jakarta',
      financialRevision: 0,
      onboardingComplete: false,
    );
  }

  @override
  void close() {}
}
