import 'dart:ui';

import 'package:encore_sheets/core/audio/audio_owner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => IsolateNameServer.removePortNameMapping(AudioOwner.portName));

  test('the one taking the sound waits until the other let go', () async {
    final said = <String>[];
    late final AudioOwner a, b;
    a = AudioOwner(() async {
      said.add('a asked');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      said.add('a gone');
      a.leave();
    });
    b = AudioOwner(() async {
      said.add('b asked');
      b.leave();
    });
    await a.take();
    expect((a.elsewhere, b.elsewhere), (false, true));
    // Again: it has it already.
    await a.take();
    expect(said, isEmpty);
    await b.take();
    said.add('b has it');
    expect(said, ['a asked', 'a gone', 'b has it']);
    expect((a.elsewhere, b.elsewhere), (true, false));
    // One leaving that no longer has it takes nothing from the other.
    a.leave();
    expect(a.elsewhere, isTrue);
    await a.take();
    expect(said.last, 'b asked');
    a.leave();
    expect((a.elsewhere, b.elsewhere), (false, false));
  });
}
