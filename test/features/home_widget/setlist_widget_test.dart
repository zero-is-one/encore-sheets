import 'dart:convert';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/home_widget/setlist_widget.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sends the widget each change once', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final titles = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SetlistWidget.channel,
      (call) async {
        if (call.method != 'show') return null;
        titles.add((jsonDecode(call.arguments as String) as Map)['title']);
        return null;
      },
    );
    Library.shared = Library.sample();
    final widget = SetlistWidget()..start();
    await tester.pump();
    expect(titles, [Library.shared.activeSetlist!.name]);

    // Nothing the widget shows changed.
    Library.shared.touch();
    await tester.pump();
    expect(titles, hasLength(1));

    final l = Library.shared.activeSetlist!;
    Library.shared.saveSetlist(l.copyWith(name: 'Renamed'));
    await tester.pump();
    expect(titles.last, 'Renamed');

    // A restore replaces the library: the new one is followed.
    Library.shared = Library.sample();
    await tester.pump();
    expect(titles.last, l.name);
    Library.shared.deleteSetlist(l.id);
    await tester.pump();
    expect(titles.last, 'Today’s setlist');
    expect(titles, hasLength(4));

    appLanguage.value = 'French';
    await tester.pump();
    appLanguage.value = 'Device';
    widget.stop();
    debugDefaultTargetPlatformOverride = null;
  });
}
