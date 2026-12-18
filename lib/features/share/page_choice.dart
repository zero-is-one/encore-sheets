/// Pages of a score, 0-based, both ends included. In a separate piece they
/// count from the piece's own first page, as the reader does.
typedef PageRange = ({int from, int to});

/// What the Pages row is set to.
enum PagesMode { all, open, range }

/// The pages of a [count]-page score to print or share: all of them, the
/// open page, or [from] to [to].
class PageChoice {
  /// Starts on all pages, with From–to filled in from the [open] pages (the
  /// first page when no page is open).
  factory PageChoice(int count, {PageRange? open}) {
    final pages = count < 1 ? 1 : count;
    final at = open == null ? null : clampPages(open, pages);
    return PageChoice._(
      count: pages,
      open: at,
      mode: PagesMode.all,
      from: (at?.from ?? 0) + 1,
      to: (at?.to ?? 0) + 1,
    );
  }

  const PageChoice._({
    required this.count,
    required this.open,
    required this.mode,
    required this.from,
    required this.to,
  });

  /// Pages in the score.
  final int count;

  /// The pages showing in the reader: two in a spread, null when none is.
  final PageRange? open;
  final PagesMode mode;

  /// The From–to fields, as page numbers (from 1). [from] ≤ [to] ≤ [count].
  final int from;
  final int to;

  /// The pages to send; null for the whole score.
  PageRange? get pages {
    final picked = switch (mode) {
      PagesMode.all => null,
      PagesMode.open => open,
      PagesMode.range => (from: from - 1, to: to - 1),
    };
    return picked == (from: 0, to: count - 1) ? null : picked;
  }

  /// How many pages go out.
  int get length => switch (pages) {
    final p? => p.to - p.from + 1,
    null => count,
  };

  PageChoice withMode(PagesMode mode) => _with(mode: mode);

  /// The reader turned to other pages.
  PageChoice withOpen(PageRange? open) => PageChoice._(
    count: count,
    open: open == null ? null : clampPages(open, count),
    mode: open == null && mode == PagesMode.open ? PagesMode.all : mode,
    from: from,
    to: to,
  );

  /// Page [n] as the first, kept inside the score. Past the last page
  /// picked, that one moves along.
  PageChoice withFrom(int n) {
    final at = n.clamp(1, count);
    return _with(from: at, to: to < at ? at : to);
  }

  /// Page [n] as the last, kept inside the score. Before the first page
  /// picked, that one moves along.
  PageChoice withTo(int n) {
    final at = n.clamp(1, count);
    return _with(from: from > at ? at : from, to: at);
  }

  PageChoice _with({PagesMode? mode, int? from, int? to}) => PageChoice._(
    count: count,
    open: open,
    mode: mode ?? this.mode,
    from: from ?? this.from,
    to: to ?? this.to,
  );
}

/// [pages] kept inside a document of [count] pages.
PageRange clampPages(PageRange pages, int count) {
  final from = pages.from.clamp(0, count - 1);
  return (from: from, to: pages.to.clamp(from, count - 1));
}
