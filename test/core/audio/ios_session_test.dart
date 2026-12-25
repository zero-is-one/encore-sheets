import 'package:encore_sheets/core/audio/ios_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
