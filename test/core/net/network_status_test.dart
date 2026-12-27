import 'package:encore_sheets/core/net/network_status.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('looks again when the app comes back', () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    var now = 'none';
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => call.method == 'check' ? [now] : null,
    );
    final status = NetworkStatus.shared;
    await pumpEventQueue();
    expect(status.offline, isTrue);

    // Wi-Fi turned on in Settings, which nobody tells the app.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    now = 'wifi';
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    await pumpEventQueue();
    expect(status.offline, isFalse);
  });
}
