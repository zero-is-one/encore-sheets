import 'package:encore_sheets/core/build_info/build_info.dart';
import 'package:encore_sheets/features/reader/settings/pages/build_info_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  tearDown(() => buildInfo.value = const BuildInfo());

  Widget app() => const LocalizedApp(
    home: Scaffold(body: SingleChildScrollView(child: BuildInfoGroup())),
  );

  testWidgets('shows the version only for builds without build info', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(find.text('Version'), findsOneWidget);
    expect(find.text('Commit'), findsNothing);
    expect(find.text('Build details'), findsOneWidget);
  });

  testWidgets('shows the commit and branch of a dev build', (tester) async {
    buildInfo.value = const BuildInfo(
      slot: 'main',
      branch: 'main',
      commit: '3c9e8da',
      dirty: true,
    );
    await tester.pumpWidget(app());
    expect(find.text('3c9e8da+changes'), findsOneWidget);
    expect(find.text('Branch'), findsOneWidget);
    expect(
      BuildInfoGroup.details(buildInfo.value),
      allOf(startsWith('Encore Sheets '), contains('Branch: main')),
    );
  });
}
