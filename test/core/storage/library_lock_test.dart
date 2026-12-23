import 'dart:async';

import 'package:encore_sheets/core/storage/library_lock.dart';
import 'package:flutter_test/flutter_test.dart';

/// Turns at changing the library as a whole.
void main() {
  test('work in a turn is part of it, what it leaves behind is not', () async {
    final log = <String>[];
    final later = Completer<void>();
    final left = Completer<void>();
    await LibraryLock.run(() async {
      await LibraryLock.run(() async => log.add('inside'));
      // Goes on after the turn, as a retry does.
      unawaited(
        later.future
            .then((_) => LibraryLock.run(() async => log.add('left')))
            .whenComplete(left.complete),
      );
    });
    final go = Completer<void>();
    final other = LibraryLock.run(() async {
      await go.future;
      log.add('other');
    });
    later.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    go.complete();
    await other;
    await left.future;
    expect(log, ['inside', 'other', 'left']);
  });
}
