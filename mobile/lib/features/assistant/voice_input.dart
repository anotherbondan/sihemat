import 'dart:async';
import 'package:flutter/services.dart';

class VoiceInputController {
  VoiceInputController({
    this.onTranscript,
    this.onState,
    this.onError,
    this.onTick,
  }) {
    _channel.setMethodCallHandler(_handleNativeEvent);
  }

  static const _channel = MethodChannel('hebat/voice-input');
  final void Function(String transcript)? onTranscript;
  final void Function(String state)? onState;
  final void Function(String message)? onError;
  final void Function(int elapsed)? onTick;
  Timer? _timer;
  int elapsed = 0;

  void _failure(String message) {
    _timer?.cancel();
    _listening = false;
    onState?.call('idle');
    onError?.call(message);
  }

  Future<void> start() async {
    try {
      await _channel.invokeMethod<void>('start');
    } on PlatformException catch (error) {
      _failure(error.message ?? 'Input suara belum tersedia.');
    } on MissingPluginException {
      _failure(
        'Input suara hanya tersedia di Android; gunakan teks di laptop.',
      );
    }
  }

  bool get isListening => _listening;
  bool _listening = false;

  Future<void> stop() async {
    _timer?.cancel();
    _listening = false;
    onState?.call('processing');
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException catch (error) {
      _failure(error.message ?? 'Input suara gagal dihentikan.');
    } on MissingPluginException {
      _failure(
        'Input suara hanya tersedia di Android; gunakan teks di laptop.',
      );
    }
  }

  Future<void> cancel() async {
    _timer?.cancel();
    _listening = false;
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException catch (error) {
      onError?.call(error.message ?? 'Input suara gagal dibatalkan.');
    } on MissingPluginException {
      // The web preview has no native voice channel.
    }
  }

  Future<void> dispose() async {
    await cancel();
    _channel.setMethodCallHandler(null);
  }

  Future<void> _handleNativeEvent(MethodCall call) async {
    final data = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
    switch (call.method) {
      case 'state':
        final state = data['state'] as String? ?? 'idle';
        _listening = state == 'listening';
        _timer?.cancel();
        if (_listening) {
          elapsed = 0;
          onTick?.call(elapsed);
          _timer = Timer.periodic(const Duration(seconds: 1), (_) {
            if (!_listening) return;
            onTick?.call(++elapsed);
            if (elapsed >= 55) stop();
          });
        }
        onState?.call(state);
      case 'result':
        _timer?.cancel();
        _listening = false;
        onState?.call('idle');
        final transcript = data['transcript'] as String?;
        if (transcript != null && transcript.trim().isNotEmpty) {
          onTranscript?.call(transcript.trim());
        }
      case 'error':
        _timer?.cancel();
        _listening = false;
        _failure(data['message'] as String? ?? 'Input suara gagal.');
    }
  }
}
