import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/reader/marks/crop_bar.dart';
import 'package:encore_sheets/features/reader/marks/crop_draft.dart';
import 'package:encore_sheets/features/reader/marks/crop_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _a4 = 0.707;

Widget _host(
  CropDraft draft, {
  required List<int> pages,
  Locale locale = const Locale('en'),
  bool cropping = true,
  Key? page,
}) => LocalizedApp(
  locale: locale,
  home: Material(
    child: CropLayout(
      aspects: cropping ? [for (final _ in pages) _a4] : null,
      controls: (_, shape) => CropBar(
        draft: draft,
        shape: shape,
        pages: pages,
        onSelectPage: draft.select,
        onDone: () {},
        onCancel: () {},
      ),
      child: _Page(key: page),
    ),
  ),
);

class _Page extends StatefulWidget {
  const _Page({super.key});

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  CropDraft draft() =>
      CropDraft(page: 0, saved: (_) => (rect: CropDraft.initial, angle: 0));

  test('goes where the page stays larger', () {
    CropBarShape at(double w, double h, int pages) =>
        CropLayout.shapeFor(Size(w, h), List.filled(pages, _a4));
    expect(at(1194, 834, 1), CropBarShape.side);
    expect(at(834, 1194, 1), CropBarShape.twoRows);
    expect(at(1194, 834, 2), CropBarShape.row);
    expect(at(1080, 810, 2), CropBarShape.twoRows);
    expect(at(400, 800, 1), CropBarShape.stacked);
  });

  // Every language, as labels differ a lot in length.
  for (final (size, pages) in [
    (const Size(1194, 834), [0]),
    (const Size(1194, 834), [0, 1]),
    (const Size(1080, 810), [0, 1]),
    (const Size(834, 1194), [0]),
    (const Size(834, 1194), [0, 1]),
    (const Size(1180, 820), [0, 1]),
    (const Size(700, 1000), [0, 1]),
    (const Size(440, 900), [0, 1]),
    (const Size(700, 360), [0]),
  ]) {
    testWidgets('controls fit and never cover the page: $size, $pages', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final locale in AppLocalizations.supportedLocales) {
        await tester.pumpWidget(_host(draft(), pages: pages, locale: locale));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$locale');
        expect(
          tester
              .getRect(find.byType(_Page))
              .overlaps(tester.getRect(find.byType(CropBar))),
          isFalse,
        );
      }
    });
  }

  testWidgets('the page keeps its state, and gets its space back', (
    tester,
  ) async {
    final d = draft();
    final finder = find.byType(_Page);
    await tester.pumpWidget(
      _host(d, pages: [0], cropping: false, page: const ValueKey(1)),
    );
    final state = tester.state(finder);
    final full = tester.getSize(finder);
    await tester.pumpWidget(_host(d, pages: [0], page: const ValueKey(1)));
    expect(tester.state(finder), same(state));
    expect(tester.getSize(finder).width, lessThan(full.width));
    await tester.pumpWidget(
      _host(d, pages: [0], cropping: false, page: const ValueKey(1)),
    );
    expect(tester.state(finder), same(state));
    expect(tester.getSize(finder), full);
  });
}
