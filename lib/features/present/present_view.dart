import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../reader/reader_models.dart';
import 'present_page.dart';

/// The second screen: the reader's page (or spread), the music only,
/// scaled to fit on black. Pages arrive over "encore/present_view" from the
/// native host, which relays them from the reader.
class PresentView extends StatefulWidget {
  const PresentView({super.key});

  static const channel = MethodChannel('encore/present_view');

  @override
  State<PresentView> createState() => _PresentViewState();
}

class _PresentViewState extends State<PresentView> {
  PresentPage? _page;

  @override
  void initState() {
    super.initState();
    PresentView.channel.setMethodCallHandler((call) async {
      if (call.method == 'show') _set(PresentPage.fromMap(call.arguments));
      return null;
    });
    unawaited(_ready());
  }

  /// The page the reader is on as this engine starts.
  Future<void> _ready() async {
    try {
      _set(
        PresentPage.fromMap(await PresentView.channel.invokeMethod('ready')),
      );
    } on Object {
      // Not hosted (or nothing to show yet): a page arrives with `show`.
    }
  }

  void _set(PresentPage? p) {
    if (p != null && mounted) setState(() => _page = p);
  }

  @override
  void dispose() {
    PresentView.channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _page;
    return ColoredBox(
      color: Colors.black,
      child: p == null
          ? const SizedBox.expand()
          : _document(
              p,
              (context, document) => document == null
                  ? const SizedBox.expand()
                  : switch (p.beside) {
                      // The next setlist piece's page shares the spread.
                      final b? => _document(
                        b,
                        (context, other) => PresentSpread(
                          document: document,
                          page: p,
                          beside: other,
                        ),
                      ),
                      null => PresentSpread(document: document, page: p),
                    },
            ),
    );
  }

  Widget _document(PresentPage p, PdfDocumentViewBuilderFunction builder) {
    final path = p.path;
    final asset = p.asset ?? '';
    // The PDF library shares one open document per key: with the revision
    // in it, an edited file is opened again.
    final key = PdfDocumentRefKey(path ?? asset, [p.revision]);
    return PdfDocumentViewBuilder(
      key: ValueKey(p.source),
      documentRef: path != null
          ? PdfDocumentRefFile(path, key: key)
          : PdfDocumentRefAsset(asset, key: key),
      builder: builder,
    );
  }
}

/// [page]'s page, or its two-up spread, as large as fits, centred. On a
/// score's last page in a setlist, the next piece's first ([beside]) can
/// share the spread.
class PresentSpread extends StatelessWidget {
  const PresentSpread({
    required this.document,
    required this.page,
    this.beside,
    super.key,
  });

  final PdfDocument document;
  final PresentPage page;
  final PdfDocument? beside;

  @override
  Widget build(BuildContext context) {
    final count = document.pages.length;
    if (count == 0) return const SizedBox.expand();
    final first = page.page.clamp(0, count - 1);
    final next = beside;
    final at = page.beside?.page ?? 0;
    final shown = <(PdfDocument, int)>[
      (document, first),
      // Before the PDF's next page: a setlist piece can be part of a
      // book, its PDF running on past its own last page.
      if (page.twoUp && next != null && at >= 0 && at < next.pages.length)
        (next, at)
      else if (page.twoUp && first + 1 < count)
        (document, first + 1),
    ];
    final ratios = [
      for (final (d, i) in shown) d.pages[i].width / d.pages[i].height,
    ];
    return Center(
      child: AspectRatio(
        aspectRatio: ratios.fold(0, (a, b) => a + b),
        child: Row(
          children: [
            for (var k = 0; k < shown.length; k++)
              Expanded(
                flex: (ratios[k] * 1000).round(),
                child: _PaperPage(
                  key: ValueKey(shown[k]),
                  document: shown[k].$1,
                  pageNumber: shown[k].$2 + 1,
                  paper: page.paper,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One PDF page on its paper tone (like the reader's page, without marks).
class _PaperPage extends StatelessWidget {
  const _PaperPage({
    required this.document,
    required this.pageNumber,
    required this.paper,
    super.key,
  });

  final PdfDocument document;
  final int pageNumber;
  final Paper paper;

  @override
  Widget build(BuildContext context) {
    Widget page = PdfPageView(
      document: document,
      pageNumber: pageNumber,
      decoration: const BoxDecoration(color: Colors.white),
    );
    final filter = paper.filter;
    if (filter != null) page = ColorFiltered(colorFilter: filter, child: page);
    return ColoredBox(color: paper.color, child: page);
  }
}
