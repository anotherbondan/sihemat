import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/voice_input.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('hebat/voice-input');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('native transcript is delivered without submitting it', () async {
    final transcripts = <String>[];
    final states = <String>[];
    final voice = VoiceInputController(
      onTranscript: transcripts.add,
      onState: states.add,
    );

    await voice.start();
    expect(calls.single.method, 'start');

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('state', {'state': 'listening'}),
          ),
          (_) {},
        );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('result', {'transcript': '  beli makan  '}),
          ),
          (_) {},
        );

    expect(voice.isListening, isFalse);
    expect(states, ['listening', 'idle']);
    expect(transcripts, ['beli makan']);
    expect(calls.map((call) => call.method), ['start']);
    await voice.dispose();
  });

  test(
    'permission/provider error leaves voice idle and exposes fallback message',
    () async {
      final errors = <String>[];
      final voice = VoiceInputController(onError: errors.add);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall('error', {'message': 'Izin mikrofon ditolak.'}),
            ),
            (_) {},
          );

      expect(voice.isListening, isFalse);
      expect(errors, ['Izin mikrofon ditolak.']);
      await voice.dispose();
    },
  );
}
