import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/widgets/score_document.dart';

/// The PDF's own links on one page (a contents page, a web address), as
/// tap targets over where the page is drawn. A tap on one that goes to a
/// page calls [onPage] (0-based); one with a web address calls [onUrl].
/// A link to a page the document leaves out (a piece's, elsewhere in its
/// book) is no target. Taps anywhere else fall through to the page (turns, controls).
class PdfLinksLayer extends StatefulWidget {
  const PdfLinksLayer({
    required this.document,
    required this.page,
    required this.onPage,
    required this.onUrl,
    super.key,
  });

  final PdfDocument document;

  /// 0-based page.
  final int page;
  final ValueChanged<int> onPage;
  final ValueChanged<Uri> onUrl;

  @override
  State<PdfLinksLayer> createState() => _PdfLinksLayerState();
}

class _PdfLinksLayerState extends State<PdfLinksLayer> {
  List<PdfLink> _links = const [];

  /// Waits for the page to be measured: pdfrx has no links for it until
  /// then.
  StreamSubscription<PdfDocumentEvent>? _measuring;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PdfLinksLayer old) {
    super.didUpdateWidget(old);
    if (old.document != widget.document || old.page != widget.page) _load();
  }

  @override
  void dispose() {
    _measuring?.cancel();
    super.dispose();
  }

  /// Each document's links, by 0-based page, once read: a page built again
  /// (turned to, slid in beside) shows them at once, without asking pdfrx.
  static final _cache = Expando<Map<int, List<PdfLink>>>();

  Future<void> _load() async {
    unawaited(_measuring?.cancel());
    _measuring = null;
    final pages = widget.document.pages;
    if (widget.page < 0 || widget.page >= pages.length) return;
    final (document, page) = (widget.document, widget.page);
    final known = _cache[document] ??= {};
    // Called from initState and didUpdateWidget: a build follows anyway.
    _links = known[page] ?? const [];
    if (known.containsKey(page)) return;
    if (!pages[page].isLoaded) {
      _measuring = document.events.listen((_) {
        final now = document.pages;
        if (page < now.length && now[page].isLoaded) _load();
      });
      return;
    }
    List<PdfLink> links;
    try {
      // Only the links the PDF holds: guessing at printed web addresses
      // would turn bits of the music's text into targets. Background work:
      // drawing the pages goes first.
      links = await Pdfrx.runAsBackgroundWork(
        () => pages[page].loadLinks(enableAutoLinkDetection: false),
      );
      known[page] = links;
    } on Object {
      links = const [];
    }
    if (!mounted || document != widget.document || page != widget.page) return;
    if (links.isEmpty && _links.isEmpty) return;
    setState(() => _links = links);
  }

  int? _pageOf(PdfLink l) => switch (l.dest) {
    final dest? => pageOfDest(widget.document, dest),
    null => null,
  };

  void _open(PdfLink l) {
    if (_pageOf(l) case final page?) return widget.onPage(page);
    if (l.url case final url?) widget.onUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    if (_links.isEmpty) return const SizedBox.shrink();
    final page = widget.document.pages[widget.page];
    return LayoutBuilder(
      builder: (context, box) {
        // The page is drawn centred, at its own shape, in the paper box
        // (ScorePage), so links follow that rectangle, not the whole box.
        final size = box.biggest;
        final k = (size.width / page.width) < (size.height / page.height)
            ? size.width / page.width
            : size.height / page.height;
        final drawn = Alignment.center.inscribe(
          Size(page.width * k, page.height * k),
          Offset.zero & size,
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final l in _links)
              if (_pageOf(l) != null || l.url != null)
                for (final r in l.rects)
                  Positioned.fromRect(
                    // A little larger than drawn, so a fingertip finds it.
                    rect: r
                        .toRectInDocument(page: page, pageRect: drawn)
                        .inflate(4),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _open(l),
                      ),
                    ),
                  ),
          ],
        );
      },
    );
  }
}
