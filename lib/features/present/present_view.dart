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
                  : PresentSpread(document: document, page: p),
            ),
    );
  }

  Widget _document(PresentPage p, PdfDocumentViewBuilderFunction builder) {
    final key = ValueKey(p.source);
    final path = p.path;
    return path != null
        ? PdfDocumentViewBuilder.file(path, key: key, builder: builder)
        : PdfDocumentViewBuilder.asset(
            p.asset ?? '',
            key: key,
            builder: builder,
          );
  }
}

/// [page]'s page, or its two-up spread, as large as fits, centred.
class PresentSpread extends StatelessWidget {
  const PresentSpread({required this.document, required this.page, super.key});

  final PdfDocument document;
  final PresentPage page;

  @override
  Widget build(BuildContext context) {
    final count = document.pages.length;
    if (count == 0) return const SizedBox.expand();
    final first = page.page.clamp(0, count - 1);
    final shown = [first, if (page.twoUp && first + 1 < count) first + 1];
    final ratios = [
      for (final i in shown) document.pages[i].width / document.pages[i].height,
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
                  document: document,
                  pageNumber: shown[k] + 1,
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
