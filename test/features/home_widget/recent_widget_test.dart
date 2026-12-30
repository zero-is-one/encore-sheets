import 'dart:convert';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/home_widget/recent_widget.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sends the widget each change once', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final sent = <Map<String, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      RecentWidget.channel,
      (call) async {
        if (call.method != 'show') return null;
        sent.add((jsonDecode(call.arguments as String) as Map).cast());
        return null;
      },
    );
    Object? first(String key) =>
        ((sent.last[key]! as List).first as Map)['title'];
    Library.shared = Library.sample();
    final widget = RecentWidget()..start();
    await tester.pump();
    expect(first('setlists'), Library.shared.activeSetlist!.name);

    // Nothing the widget shows changed.
    Library.shared.touch();
    await tester.pump();
    expect(sent, hasLength(1));

    final l = Library.shared.activeSetlist!;
    Library.shared.saveSetlist(l.copyWith(name: 'Renamed'));
    await tester.pump();
    expect(first('setlists'), 'Renamed');

    // Opening a score tells no one: sent as the app leaves the screen.
    final score = Library.shared.scores.last;
    Library.shared.opened(score.id);
    await tester.pump();
    expect(sent, hasLength(2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(first('scores'), score.title);
    expect(sent, hasLength(3));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    // A restore replaces the library: the new one is followed.
    Library.shared = Library.sample();
    await tester.pump();
    expect(first('setlists'), l.name);

    appLanguage.value = 'French';
    await tester.pump();
    expect(sent.last['scoresHeading'], 'Partitions récentes');
    appLanguage.value = 'Device';
    widget.stop();
    debugDefaultTargetPlatformOverride = null;
  });
}
