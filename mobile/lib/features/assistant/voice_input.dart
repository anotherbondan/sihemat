import 'package:flutter/services.dart';

class VoiceInputController {
  VoiceInputController({this.onTranscript, this.onState, this.onError}) {
    _channel.setMethodCallHandler(_handleNativeEvent);
  }

  static const _channel = MethodChannel('hebat/voice-input');
  final void Function(String transcript)? onTranscript;
  final void Function(String state)? onState;
  final void Function(String message)? onError;

  Future<void> start() async {
    try {
      await _channel.invokeMethod<void>('start');
    } on PlatformException catch (error) {
      onError?.call(error.message ?? 'Input suara belum tersedia.');
    } on MissingPluginException {
      onError?.call(
        'Input suara hanya tersedia di Android; gunakan teks di laptop.',
      );
    }
  }

  bool get isListening => _listening;
  bool _listening = false;

  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException catch (error) {
      onError?.call(error.message ?? 'Input suara gagal dihentikan.');
    } on MissingPluginException {
      onError?.call(
        'Input suara hanya tersedia di Android; gunakan teks di laptop.',
      );
    }
  }

  Future<void> cancel() async {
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
        onState?.call(state);
      case 'result':
        final transcript = data['transcript'] as String?;
        if (transcript != null && transcript.trim().isNotEmpty) {
          onTranscript?.call(transcript.trim());
        }
      case 'error':
        _listening = false;
        onError?.call(data['message'] as String? ?? 'Input suara gagal.');
    }
  }
}
