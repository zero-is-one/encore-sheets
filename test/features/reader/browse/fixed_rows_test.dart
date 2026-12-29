import 'package:encore_sheets/features/reader/browse/fixed_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('sections share one measured row, and follow its height', (
    tester,
  ) async {
    final height = RowHeight();
    var measured = 0;
    final built = <int>{};
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> pump(double tall) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            for (var s = 0; s < 20; s++)
              SliverMainAxisGroup(
                slivers: [
                  fixedRows(
                    count: 3,
                    gap: 2,
                    height: height,
                    prototype: s > 0
                        ? null
                        : Builder(
                            builder: (_) {
                              measured++;
                              return SizedBox(height: tall);
                            },
                          ),
                    row: (i) {
                      built.add(s);
                      return Text('$s-$i');
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
    double top(String row) => tester.getTopLeft(find.text(row)).dy;

    await pump(40);
    expect(measured, 1);
    // 600 px and what's kept ready under it, 126 a section: not the rest.
    expect(built, {0, 1, 2, 3, 4, 5, 6});
    expect(scroll.position.maxScrollExtent, 60 * 42 - 600);
    expect(top('0-1'), 42);
    expect(top('1-0'), 3 * 42);
    expect(top('3-2'), 11 * 42);

    // Down to the last section and back.
    scroll.jumpTo(60 * 42 - 600);
    await tester.pump();
    expect(top('19-2'), 600 - 42);
    scroll.jumpTo(0);
    await tester.pump();
    expect(top('3-2'), 11 * 42);
    expect(find.text('19-2', skipOffstage: false), findsNothing);

    // Larger text, say.
    await pump(60);
    expect(top('1-0'), 3 * 62);
    expect(top('2-1'), 7 * 62);
  });
}
