import 'dart:io';

import 'package:encore_sheets/core/widgets/encore_mark.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the mark draws the path in assets/brand/logo.svg', () {
    final svg = File('assets/brand/logo.svg').readAsStringSync();
    final d = RegExp(r' d="([^"]+)"').firstMatch(svg)!.group(1);
    expect(encoreMarkPathData, d);
  });

  test('the Android launcher icons use the same path', () {
    for (final name in ['amber', 'ink', 'white']) {
      final xml = File(
        'android/app/src/main/res/drawable/ic_launcher_mark_$name.xml',
      ).readAsStringSync();
      expect(xml, contains('android:pathData="$encoreMarkPathData"'));
    }
  });
}
