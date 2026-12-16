import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/widgets/connection_notice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  late Ensemble e;
  var taps = 0;

  Future<void> pump(WidgetTester tester, {required bool quiet}) async {
    e = Ensemble.separate();
    taps = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                ),
              ),
              Center(
                child: ConnectionNotice(quiet: quiet, session: e),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void set(EnsembleConnection c) => e.update(() {
    e
      ..role = EnsembleRole.follow
      ..connection = c;
  });

  testWidgets('says it reconnects, then to turn by hand, then keeps short', (
    tester,
  ) async {
    await pump(tester, quiet: false);
    expect(find.byType(Text), findsNothing);
    set(EnsembleConnection.reconnecting);
    await tester.pump();
    expect(find.text('Reconnecting…'), findsOneWidget);
    set(EnsembleConnection.lost);
    await tester.pump();
    expect(find.text('Lost the leader'), findsOneWidget);
    expect(find.textContaining('Turn pages yourself'), findsOneWidget);
    // The page under it still turns.
    await tester.tapAt(tester.getCenter(find.text('Lost the leader')));
    expect(taps, 1);
    await tester.pump(ConnectionNotice.showFor);
    expect(find.textContaining('Turn pages yourself'), findsNothing);
    set(EnsembleConnection.connected);
    await tester.pump();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('performing: only an icon, which takes no taps', (tester) async {
    await pump(tester, quiet: true);
    set(EnsembleConnection.lost);
    await tester.pump();
    expect(find.text('Lost the leader'), findsNothing);
    expect(find.byType(Icon), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(ConnectionNotice)));
    expect(taps, 1);
  });
}
