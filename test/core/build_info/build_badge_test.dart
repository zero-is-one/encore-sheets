import 'package:encore_sheets/core/build_info/build_badge.dart';
import 'package:encore_sheets/core/build_info/build_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => buildInfo.value = const BuildInfo());

  Widget app() => const MaterialApp(home: BuildBadge(child: Text('page')));

  testWidgets('shows nothing extra without build info', (tester) async {
    buildInfo.value = const BuildInfo();
    await tester.pumpWidget(app());
    expect(find.text('page'), findsOneWidget);
    expect(find.textContaining('·'), findsNothing);
  });

  testWidgets('shows slot and commit, updates, and shrinks on tap', (
    tester,
  ) async {
    buildInfo.value = const BuildInfo(slot: 'main', commit: 'aaaaaaa');
    await tester.pumpWidget(app());
    expect(find.text('main · aaaaaaa'), findsOneWidget);

    buildInfo.value = const BuildInfo(
      slot: 'main',
      commit: 'bbbbbbb',
      dirty: true,
    );
    await tester.pump();
    expect(find.text('main · bbbbbbb+changes'), findsOneWidget);

    await tester.tap(find.text('main · bbbbbbb+changes'));
    await tester.pump();
    expect(find.textContaining('bbbbbbb'), findsNothing);
  });
}
