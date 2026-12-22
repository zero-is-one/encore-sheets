import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_page.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A portrait page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) return Future<PdfImage?>.value();
    return super.noSuchMethod(invocation);
  }
}

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [_Page()];
}

void main() {
  test('a page zoomed out past the fit keeps its zoom', () {
    const zoom = PageZoom(0.5, 0.25, 0.25);
    const size = Size(800, 600);
    final back = PageZoom.of(zoom.matrix(size), size);
    expect(back.toJson(), zoom.toJson());
  });

  testWidgets('a page left zoomed out shows at the fit once that is off', (
    tester,
  ) async {
    final settings = GeneralSettings.shared;
    final before = settings.zoomOut;
    addTearDown(() => settings.zoomOut = before);
    final here = _Document();
    final next = _Document();
    const zoom = PageZoom(0.5, 0.25, 0.25);

    /// How wide this page and the next piece's show, both left zoomed out.
    Future<List<double>> widths({required bool zoomOut}) async {
      settings.zoomOut = zoomOut;
      await tester.pumpWidget(
        LocalizedApp(
          home: ScoreView(
            key: UniqueKey(),
            document: here,
            page: 0,
            direction: 0,
            twoUp: false,
            scrollMode: false,
            paper: Paper.white,
            prefs: ReaderPrefs(),
            enabled: true,
            pageZoom: (_) => zoom,
            nextPiece: ScoreNeighbour(
              document: next,
              first: 0,
              twoUp: false,
              continuous: false,
              layout: const ScoreLayout(),
              paper: Paper.white,
              zoom: zoom,
            ),
            onTurn: (_) {},
            onPastEnd: (_) {},
            onPageChanged: (_) {},
            onToggleControls: () {},
            onAnnotate: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      return [
        for (final d in [here, next])
          tester
              .getRect(
                find.byWidgetPredicate(
                  (w) => w is ScorePage && identical(w.document, d),
                  skipOffstage: false,
                ),
              )
              .width,
      ];
    }

    // A 3:4 page, 600 high at the fit.
    expect(await widths(zoomOut: true), [225, 225]);
    expect(await widths(zoomOut: false), [450, 450]);
  });
}
