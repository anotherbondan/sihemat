import 'dart:math';
import 'package:flutter/services.dart';
import '../ledger/ledger_repository.dart';

class PushPermission {
  const PushPermission(this.permission, {this.token});
  final String permission;
  final String? token;
}

abstract interface class PushPermissionGateway {
  Future<PushPermission> read();
  Future<PushPermission> request();
}

class NativePushPermission implements PushPermissionGateway {
  static const channel = MethodChannel('hebat/notification-permission');
  Future<PushPermission> _call(String method) async {
    try {
      final status = await channel.invokeMethod<String>(method);
      return PushPermission(
        const ['permitted', 'denied', 'unknown'].contains(status)
            ? status!
            : 'unknown',
      );
    } on PlatformException {
      return const PushPermission('unknown');
    } on MissingPluginException {
      return const PushPermission('unknown');
    }
  }

  @override
  Future<PushPermission> read() => _call('read');
  @override
  Future<PushPermission> request() => _call('request');
}

/// One authenticated session. Writes serialize and retries reuse the original operation.
class PushSession {
  PushSession(this.repository, this.gateway);
  final LedgerRepository repository;
  final PushPermissionGateway gateway;
  final id = _uuid();
  int revision = 0;
  String permission = 'unknown';
  bool synchronized = false;
  bool closed = false;
  LedgerOperation? _pending;
  Future<void> _tail = Future.value();

  static String _uuid() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> _serialize(Future<void> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.catchError((Object _) {});
    return next;
  }

  Future<void> _savePending() async {
    if (_pending == null) return;
    final data = await repository.save(_pending!);
    if (data['id'] != id ||
        data['device_revision'] is! int ||
        data['permission'] is! String) {
      throw LedgerFailure.unavailable;
    }
    revision = data['device_revision'] as int;
    _pending = null;
  }

  Future<void> sync({bool request = false}) => _serialize(() async {
    if (closed) return;
    synchronized = false;
    await _savePending();
    final state = request ? await gateway.request() : await gateway.read();
    final effective = permission == 'permitted' && state.permission == 'denied'
        ? 'revoked'
        : state.permission;
    permission = state.permission;
    _pending = LedgerOperation('PUT', 'push-devices/$id', {
      'expected_device_revision': revision,
      'permission': effective,
      if (state.token != null && effective == 'permitted') 'token': state.token,
    });
    await _savePending();
    synchronized = true;
  });

  Future<void> revoke() => _serialize(() async {
    closed = true;
    await _savePending();
    _pending = LedgerOperation('PUT', 'push-devices/$id', {
      'expected_device_revision': revision,
      'permission': 'revoked',
    });
    await _savePending();
  });
}
