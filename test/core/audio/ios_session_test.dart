import 'package:encore_sheets/core/audio/audio_engine.dart';
import 'package:encore_sheets/core/audio/ios_session.dart';
import 'package:encore_sheets/features/reader/practice/audio/mic.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

/// A microphone that notes when it's opened.
class _Microphone extends Fake implements AudioRecorder {
  _Microphone(this.events);

  final List<String> events;

  @override
  Future<bool> hasPermission({bool request = true}) async => true;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    events.add('opened');
    return const Stream.empty();
  }

  @override
  Future<void> start(RecordConfig config, {required String path}) async =>
      events.add('opened');

  @override
  Stream<RecordState> onStateChanged() => const Stream.empty();
}

void main() {
  group('the session is set up before', () {
    late List<String> events;
    setUp(() {
      events = [];
      onPrepareIosSession = () => events.add('set up');
    });
    tearDown(() {
      onPrepareIosSession = null;
      expect(events, ['set up', 'opened']);
    });

    test('the sound engine opens', () async {
      final engine = AudioEngine.test(() async => events.add('opened'));
      expect(await engine.start(), isTrue);
    });

    test('the tuner listens', () async {
      final ear = PitchListener(recorder: _Microphone(events));
      expect(await ear.start((_) {}), isTrue);
    });

    test('a take is recorded', () async {
      final recorder = TakeRecorder(recorder: _Microphone(events));
      expect(await recorder.start('take.m4a'), isTrue);
    });
  });

  test('the session is set up once, whoever asks first', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final calls = <String>[];
    const channel = MethodChannel('com.ryanheise.audio_session');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return null;
        });
    await prepareIosSession(ios: false);
    expect(calls, isEmpty);
    await Future.wait([
      prepareIosSession(ios: true),
      prepareIosSession(ios: true),
    ]);
    await prepareIosSession(ios: true);
    expect(calls.where((c) => c == 'setConfiguration'), hasLength(1));
  });
}
