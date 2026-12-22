import 'package:encore_sheets/core/keep_awake.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a sync being done leaves the screen on for the reader', () {
    addTearDown(KeepAwake.resetToggle);
    var awake = false;
    KeepAwake.toggle = (on) async => awake = on;
    final sync = Object();
    KeepAwake.set('reader', on: true);
    KeepAwake.set(sync, on: true);
    KeepAwake.set(sync, on: false);
    expect(awake, isTrue);
    KeepAwake.set('reader', on: false);
    expect(awake, isFalse);

    // Closing the reader mid-sync, too.
    KeepAwake.set('reader', on: true);
    KeepAwake.set(sync, on: true);
    KeepAwake.set('reader', on: false);
    expect(awake, isTrue);
    KeepAwake.set(sync, on: false);
    expect(awake, isFalse);
  });
}
