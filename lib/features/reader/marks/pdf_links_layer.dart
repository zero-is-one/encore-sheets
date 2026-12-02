import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// The PDF's own links on one page (a contents page, a web address), as
/// tap targets over where the page is drawn. A tap on one that goes to a
/// page calls [onPage] (0-based); one with a web address calls [onUrl].
/// Taps anywhere else fall through to the page (turns, controls).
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

  Future<void> _load() async {
    final pages = widget.document.pages;
    if (widget.page < 0 || widget.page >= pages.length) return;
    final (document, page) = (widget.document, widget.page);
    List<PdfLink> links;
    try {
      // Only the links the PDF holds: guessing at printed web addresses
      // would turn bits of the music's text into targets.
      links = await pages[page].loadLinks(enableAutoLinkDetection: false);
    } on Object {
      links = const [];
    }
    if (!mounted || document != widget.document || page != widget.page) return;
    setState(() => _links = links);
  }

  void _open(PdfLink l) {
    final dest = l.dest;
    if (dest != null) return widget.onPage(dest.pageNumber - 1);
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
              if (l.dest != null || l.url != null)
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
