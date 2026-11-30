import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/links/deep_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('an unknown score says so and stays put', (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    final navigator = GlobalKey<NavigatorState>();
    final deepLinks = DeepLinks(navigator, links: links.stream)..start();
    addTearDown(deepLinks.dispose);
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: navigator, home: const Text('home')),
    );

    links.add(Uri.parse('encore://ensemble/ABC123'));
    await tester.pump();
    expect(find.textContaining('library'), findsNothing);

    links.add(Uri.parse('encore://score/9999'));
    await tester.pump();
    await tester.pump();
    expect(find.text('That score isn\'t in this library'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
    // Let the toast time out.
    await tester.pump(const Duration(seconds: 5));
  });
}
