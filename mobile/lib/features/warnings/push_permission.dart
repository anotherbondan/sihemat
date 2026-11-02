import 'dart:math';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../ledger/ledger_repository.dart';
import '../auth/auth_repository.dart';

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
  NativePushPermission() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'tokenChanged') changes.add(null);
      if (call.method == 'openWarnings') opens.add(null);
    });
  }
  final changes = StreamController<void>.broadcast();
  final opens = StreamController<void>.broadcast();
  Future<bool> opened() async {
    try {
      return await channel.invokeMethod<bool>('opened') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> deactivate() async {
    try {
      await channel.invokeMethod<void>('deactivate');
    } on MissingPluginException {
      /* No native push on this platform. */
    } on PlatformException {
      /* Server revocation remains authoritative. */
    }
  }

  static const channel = MethodChannel('hebat/notification-permission');
  Future<PushPermission> _call(String method) async {
    try {
      final value = await channel.invokeMethod<dynamic>(method);
      final status = value is Map ? value['permission'] : value;
      return PushPermission(
        const ['permitted', 'denied', 'unknown'].contains(status)
            ? status as String
            : 'unknown',
        token: value is Map && value['token'] is String
            ? value['token'] as String
            : null,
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
  PushSession(this.repository, this.gateway, {this.store});
  final LedgerRepository repository;
  final PushPermissionGateway gateway;
  String id = _uuid();
  final SessionStore? store;
  bool _loaded = false;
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
    await _persist();
  }

  Future<void> _persist() async {
    await store?.write(
      jsonEncode({
        'id': id,
        'revision': revision,
        'permission': permission,
        if (_pending != null)
          'pending': {
            'method': _pending!.method,
            'path': _pending!.path,
            'body': _pending!.body,
            'key': _pending!.key,
          },
      }),
    );
  }

  Future<void> _restore() async {
    if (_loaded) return;
    final raw = await store?.read();
    if (raw != null) {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['id'] is! String ||
          !RegExp(r'^[0-9a-f-]{36}$').hasMatch(value['id'] as String) ||
          value['revision'] is! int ||
          (value['revision'] as int) < 0) {
        throw LedgerFailure.unavailable;
      }
      id = value['id'] as String;
      revision = value['revision'] as int;
      permission = value['permission'] as String;
      if (value['pending'] is Map<String, dynamic>) {
        final pending = value['pending'] as Map<String, dynamic>;
        if (pending['method'] != 'PUT' ||
            pending['path'] != 'push-devices/$id' ||
            pending['key'] is! String) {
          throw LedgerFailure.unavailable;
        }
        _pending = LedgerOperation.restore(
          'PUT',
          pending['path'] as String,
          pending['body'] as Map<String, dynamic>,
          pending['key'] as String,
        );
      }
    }
    _loaded = true;
  }

  Future<void> sync({bool request = false}) => _serialize(() async {
    if (closed) return;
    await _restore();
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
    await _persist();
    await _savePending();
    synchronized = true;
  });

  Future<void> revoke() => _serialize(() async {
    closed = true;
    if (gateway is NativePushPermission) {
      await (gateway as NativePushPermission).deactivate();
    }
    await _restore();
    await _savePending();
    _pending = LedgerOperation('PUT', 'push-devices/$id', {
      'expected_device_revision': revision,
      'permission': 'revoked',
    });
    permission = 'revoked';
    await _persist();
    await _savePending();
  });
}
