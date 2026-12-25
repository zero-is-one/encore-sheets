import 'dart:isolate';
import 'dart:ui';

import 'package:encore_sheets/core/audio/audio_owner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => IsolateNameServer.removePortNameMapping(AudioOwner.portName));

  test('two wanting it at once have it one after the other', () async {
    final has = <String>{};
    late final Map<String, AudioOwner> all;
    AudioOwner owner(String name) => AudioOwner(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      has.remove(name);
      all[name]!.leave();
    });
    all = {
      for (final n in ['a', 'b', 'c']) n: owner(n),
    };
    Future<void> take(String name) async {
      await all[name]!.take();
      expect(has, isEmpty);
      has.add(name);
    }

    await take('a');
    await Future.wait([take('b'), take('c')]);
    expect(all.values.where((o) => !o.elsewhere), hasLength(1));
    expect(all[has.single]!.elsewhere, isFalse);
  });

  test('one that is gone is not waited for long', () async {
    final gone = ReceivePort();
    IsolateNameServer.registerPortWithName(gone.sendPort, AudioOwner.portName);
    gone.close();
    final a = AudioOwner(
      () async {},
      answers: const Duration(milliseconds: 50),
    );
    expect(a.elsewhere, isTrue);
    await a.take();
    expect(a.elsewhere, isFalse);
  });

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
