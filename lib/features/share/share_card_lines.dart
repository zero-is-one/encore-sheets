part of 'share_card.dart';

/// The Share card's words and lines.
extension _Lines on _ShareCardState {
  String get _title {
    final l10n = context.l10n;
    final name = _setlist?.name ?? (_single ? _scores.single.title : '');
    return switch (widget.kind) {
      ShareKind.list => l10n.shareTitleList,
      ShareKind.print => l10n.printTitle(name),
      ShareKind.share =>
        _setlist == null && !_single
            ? l10n.shareTitleScores(_scores.length)
            : l10n.shareTitle(name),
    };
  }

  /// The main button, saying how much goes out.
  String get _action {
    final l10n = context.l10n;
    final pages = _single
        ? _pages.length
        : _scores.fold(0, (n, s) => n + s.pages);
    if (_printing) return l10n.printPages(pages);
    return switch (_made) {
      ShareFormat.pdf =>
        _single || _oneFile || _scores.length == 1
            ? l10n.sharePages(pages)
            : l10n.sharePdfs(ShareJob.once(_scores).length),
      ShareFormat.encoreFile => l10n.shareEncoreFiles(
        _setlist == null ? ShareJob.once(_scores).length : 1,
      ),
      ShareFormat.textList => l10n.shareTextListGo,
      ShareFormat.spreadsheet => l10n.shareRows(_scores.length),
    };
  }

  List<Widget> _lines() => [
    ?_whatLine(),
    if (_formats.length > 1) _formatLine(),
    if (_made == ShareFormat.pdf) ...[
      if (_single && _pages.count > 1) _pagesLine(),
      if (!_single && !_printing && _scores.length > 1) _filesLine(),
      if (_layers.offered) _markingsLine(),
    ],
    if (_made == ShareFormat.spreadsheet) _columnsLine(),
  ];

  /// This score or the setlist; all scores or the filtered ones.
  Widget? _whatLine() {
    final l10n = context.l10n;
    final list = widget.kind == ShareKind.list;
    final filtered = widget.filtered;
    if (list ? filtered == null : widget.setlist == null) return null;
    if (widget.scores.isEmpty) return null;
    return _choice(
      list ? l10n.shareLineScores : l10n.shareLineWhat,
      list
          ? [
              l10n.shareScoresAll(widget.scores.length),
              l10n.shareScoresFiltered(filtered!.length),
            ]
          : [l10n.shareTargetScore, l10n.shareTargetSetlist],
      _second ? 1 : 0,
      (i) {
        _second = i == 1;
        _looked = null;
      },
    );
  }

  /// A line with a menu of [options]; [pick] is what choosing one changes.
  Widget _choice(
    String label,
    List<String> options,
    int selected,
    ValueChanged<int> pick,
  ) => ShareLine(
    key: ValueKey(label),
    label: label,
    value: options[selected],
    menu: (_) => ShareMenuList(
      rows: [
        for (final (i, option) in options.indexed)
          ShareChoiceRow(
            label: option,
            selected: i == selected,
            onPick: () => _change(() => pick(i)),
          ),
      ],
    ),
  );

  Widget _formatLine() {
    final l10n = context.l10n;
    return ShareLine(
      key: const ValueKey('format'),
      label: l10n.shareLineFormat,
      value: _made.title(l10n),
      menuWidth: 330,
      menu: (_) => ShareMenuList(
        rows: [
          for (final f in _formats)
            ShareChoiceRow(
              icon: f.icon,
              label: f.title(l10n),
              detail: f.description(l10n),
              selected: f == _made,
              onPick: () => _change(() => _format = f),
            ),
        ],
      ),
    );
  }

  Widget _filesLine() {
    final l10n = context.l10n;
    return _choice(
      l10n.shareLineFiles,
      [l10n.shareFilesOne, l10n.shareFilesEach],
      _oneFile ? 0 : 1,
      (i) => _oneFile = i == 0,
    );
  }

  Widget _pagesLine() {
    final l10n = context.l10n;
    final open = _pages.open;
    final modes = [
      (PagesMode.all, l10n.sharePagesAll),
      if (open != null)
        (
          PagesMode.open,
          open.from == open.to ? l10n.sharePagesThis : l10n.sharePagesThese,
        ),
      (PagesMode.range, l10n.sharePagesRange),
    ];
    final range = _pages.mode == PagesMode.range;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShareLine(
          key: const ValueKey('pages'),
          label: l10n.shareLinePages,
          value: range
              ? l10n.sharePagesSays(_pages.from, _pages.to, _pages.count)
              : modes.firstWhere((m) => m.$1 == _pages.mode).$2,
          menu: (_) => ShareMenuList(
            rows: [
              for (final (mode, label) in modes)
                ShareChoiceRow(
                  label: label,
                  selected: mode == _pages.mode,
                  onPick: () => _change(() => _pages = _pages.withMode(mode)),
                ),
            ],
          ),
        ),
        if (range)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PageFields(
              choice: _pages,
              onChanged: (c) => _change(() => _pages = c),
            ),
          ),
      ],
    );
  }

  Widget _markingsLine() {
    final l10n = context.l10n;
    return ShareLine(
      key: const ValueKey('markings'),
      label: l10n.shareLineMarkings,
      value: chosenOf(l10n, _layers.count, _layers.total),
      menuWidth: 250,
      menu: (_) => StatefulBuilder(
        builder: (context, refresh) {
          void set(LayerChoice choice) {
            _change(() => _looked = choice);
            refresh(() {});
          }

          final layers = _layers;
          return ShareMenuList(
            quick: [
              (label: l10n.shareVisible, onTap: () => set(layers.visible)),
              (label: l10n.shareAll, onTap: () => set(layers.all)),
              (label: l10n.commonNone, onTap: () => set(layers.none)),
            ],
            rows: [
              for (final (i, row) in layers.rows.indexed)
                ShareSwitchRow(
                  label: row.name,
                  detail: row.hidden ? l10n.shareLayerHidden : null,
                  on: layers.ticked(i),
                  onTap: () => set(layers.toggled(i)),
                ),
              if (layers.pasted case final pasted?)
                ShareSwitchRow(
                  label: l10n.shareMarkingsPasted,
                  on: pasted,
                  onTap: () => set(layers.withPasted(on: !pasted)),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _columnsLine() {
    final l10n = context.l10n;
    return ShareLine(
      key: const ValueKey('columns'),
      label: l10n.shareLineColumns,
      value: chosenOf(l10n, _columnsOn.length, _columns.length),
      menuWidth: 250,
      menu: (_) => StatefulBuilder(
        builder: (context, refresh) {
          void set(Set<String> on) {
            _change(() => _on = on);
            refresh(() {});
          }

          return ShareMenuList(
            quick: [
              (label: l10n.shareUsual, onTap: () => set(_usual)),
              (
                label: l10n.shareAll,
                onTap: () => set({for (final c in _columns) c.id}),
              ),
              (label: l10n.commonNone, onTap: () => set(const {})),
            ],
            rows: [
              for (final c in _columns)
                ShareSwitchRow(
                  label: c.name,
                  on: _columnsOn.contains(c.id),
                  onTap: () => set(
                    _columnsOn.contains(c.id)
                        ? _columnsOn.difference({c.id})
                        : {..._columnsOn, c.id},
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
