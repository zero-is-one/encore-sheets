import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/other_apps/forscore/bplist.dart';
import 'package:flutter_test/flutter_test.dart';

import 'bplist_writer.dart';

void main() {
  test('reads back every kind of value', () {
    final when = DateTime.utc(2026, 4, 16, 16, 38, 32);
    final value = {
      'title': 'Waltz',
      'unicode': 'Für Elise ♯',
      'n': 42,
      'negative': -3,
      'pi': 3.25,
      'yes': true,
      'no': false,
      'when': when,
      'data': Uint8List.fromList([1, 2, 3]),
      'list': [
        1,
        'two',
        [3],
      ],
      'long': List.generate(20, (i) => i),
      'longText': 'x' * 40,
      'nothing': null,
    };
    expect(readBplist(writeBplist(value)), value);
  });

  test('refuses what is not a binary plist', () {
    expect(
      () => readBplist(Uint8List.fromList(utf8.encode('<plist></plist>'))),
      throwsA(isA<BplistException>()),
    );
    final cut = writeBplist({'a': 'b'});
    expect(
      () => readBplist(Uint8List.sublistView(cut, 0, cut.length - 40)),
      throwsA(isA<BplistException>()),
    );
  });

  test('unpacks a keyed archive', () {
    // root → a Stroke object with a color and an array of two numbers.
    final archive = {
      r'$archiver': 'NSKeyedArchiver',
      r'$top': {'root': const PlistUid(1)},
      r'$objects': [
        r'$null',
        {
          r'$class': const PlistUid(5),
          'color': const PlistUid(2),
          'points': const PlistUid(3),
          'empty': const PlistUid(0),
        },
        'red',
        {
          r'$class': const PlistUid(4),
          'NS.objects': [const PlistUid(6), const PlistUid(7)],
        },
        {
          r'$classname': 'NSArray',
          r'$classes': ['NSArray', 'NSObject'],
        },
        {
          r'$classname': 'Stroke',
          r'$classes': ['Stroke', 'NSObject'],
        },
        1.5,
        2.5,
      ],
      r'$version': 100000,
    };
    final read = readBplist(writeBplist(archive));
    expect(unarchiveKeyed(read), {
      r'$class': 'Stroke',
      'color': 'red',
      'points': [1.5, 2.5],
      'empty': null,
    });
  });
}
