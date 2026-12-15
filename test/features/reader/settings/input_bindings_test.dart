import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const home = LogicalKeyboardKey.home;
  const end = LogicalKeyboardKey.end;

  test('Top and Bottom of this page start on Home and End', () {
    final b = InputBindings();
    expect(b.keys[ReaderAction.pageTop], [home]);
    expect(b.keys[ReaderAction.pageBottom], [end]);
  });

  test('a save from before the new actions gives them Home and End', () {
    final b = InputBindings()
      ..applySaved({
        'next': [LogicalKeyboardKey.space.keyId],
        'previous': <Object?>[],
      });
    expect(b.keys[ReaderAction.next], [LogicalKeyboardKey.space]);
    expect(b.keys[ReaderAction.pageTop], [home]);
    expect(b.keys[ReaderAction.pageBottom], [end]);
  });

  test('a key the save already binds elsewhere stays there', () {
    final b = InputBindings()
      ..applySaved({
        'scoreStart': [home.keyId],
      });
    expect(b.keys[ReaderAction.scoreStart], [home]);
    expect(b.keys[ReaderAction.pageTop], isEmpty);
    expect(b.keys[ReaderAction.pageBottom], [end]);
  });

  test('a save from before the tool and tab actions keeps every key', () {
    final b = InputBindings()
      ..applySaved({
        'metronome': [LogicalKeyboardKey.f8.keyId],
        'jumpOrTurn': [LogicalKeyboardKey.f9.keyId],
        'previousPiece': [LogicalKeyboardKey.f10.keyId],
      });
    expect(b.keys[ReaderAction.metronome], [LogicalKeyboardKey.f8]);
    expect(b.keys[ReaderAction.jumpOrTurn], [LogicalKeyboardKey.f9]);
    expect(b.keys[ReaderAction.previousPiece], [LogicalKeyboardKey.f10]);
    expect(b.keys[ReaderAction.openTuner], isEmpty);
    expect(b.keys[ReaderAction.closeTab], isEmpty);
  });

  test('a save that has the new actions keeps what it says', () {
    final b = InputBindings()
      ..applySaved({
        'pageTop': <Object?>[],
        'pageBottom': [LogicalKeyboardKey.f13.keyId],
      });
    expect(b.keys[ReaderAction.pageTop], isEmpty);
    expect(b.keys[ReaderAction.pageBottom], [LogicalKeyboardKey.f13]);
  });
}
