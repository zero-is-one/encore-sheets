import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../layer_choice.dart';
import '../page_choice.dart';
import '../print_prefs.dart';
import 'layer_ticks.dart';
import 'pages_row.dart';

/// What to print: the whole setlist or just the score (only [pages] of it,
/// when set), and with markings (just those on [layers], when set) or clean.
typedef PrintChoice = ({
  bool wholeSetlist,
  PageRange? pages,
  bool markings,
  Set<int>? layers,
});

/// Asks which pages to print ([openPages] are the ones showing), with or
/// without markings (the last answer is remembered) and, given [setlist]
/// (which contains [score]), whether to print just [score] or all of it;
/// null when cancelled.
Future<PrintChoice?> askPrintChoice(
  BuildContext context, {
  required Score score,
  PageRange? openPages,
  Setlist? setlist,
}) async {
  final choice = await showDialog<PrintChoice>(
    context: context,
    builder: (_) => _PrintChoiceDialog(
      score: score,
      openPages: openPages,
      setlist: setlist,
    ),
  );
  if (choice != null) PrintPrefs.markings = choice.markings;
  return choice;
}

class _PrintChoiceDialog extends StatefulWidget {
  const _PrintChoiceDialog({required this.score, this.openPages, this.setlist});

  final Score score;
  final PageRange? openPages;
  final Setlist? setlist;

  @override
  State<_PrintChoiceDialog> createState() => _PrintChoiceDialogState();
}

class _PrintChoiceDialogState extends State<_PrintChoiceDialog> {
  bool _wholeSetlist = false;
  bool _markings = PrintPrefs.markings;
  late PageChoice _pages = PageChoice(
    widget.score.pages,
    open: widget.openPages,
  );

  late LayerChoice _scoreLayers = LayerChoice.of(widget.score);
  late LayerChoice _setlistLayers = LayerChoice.ofAll(
    widget.setlist?.scores ?? const [],
  );

  LayerChoice get _layers => _wholeSetlist ? _setlistLayers : _scoreLayers;

  void _setLayers(LayerChoice c) => setState(() {
    if (_wholeSetlist) {
      _setlistLayers = c;
    } else {
      _scoreLayers = c;
    }
  });

  void _print() => Navigator.of(context).pop((
    wholeSetlist: _wholeSetlist,
    pages: _wholeSetlist ? null : _pages.pages,
    markings: _markings,
    layers: _layers.layers,
  ));

  static int _pagesIn(Setlist setlist) =>
      setlist.scores.fold(0, (n, s) => n + s.pages);

  /// This score or the whole [setlist].
  Widget _scope(AppLocalizations l10n, Setlist setlist) {
    final scores = setlist.scores;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    Widget choice(bool whole, String title, String detail) =>
        RadioListTile<bool>(
          value: whole,
          activeColor: EncoreColors.amber,
          contentPadding: EdgeInsets.zero,
          title: Text(title, style: EncoreText.sans(size: TextSize.body)),
          subtitle: Text(detail, style: muted),
        );
    return RadioGroup<bool>(
      groupValue: _wholeSetlist,
      onChanged: (v) => setState(() => _wholeSetlist = v ?? false),
      child: Column(
        children: [
          choice(
            false,
            l10n.printScopeScore,
            '${widget.score.title} · '
            '${l10n.commonPageCount(widget.score.pages)}',
          ),
          choice(
            true,
            l10n.printScopeSetlist,
            '${setlist.name} · '
            '${l10n.commonScoreCount(scores.length)} · '
            '${l10n.commonPageCount(_pagesIn(setlist))}',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setlist = widget.setlist;
    void toggleMarkings() => setState(() => _markings = !_markings);
    return AlertDialog(
      backgroundColor: EncoreColors.ink,
      // Over a keyboard, or in a low window.
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(
        l10n.toolsPrint,
        style: EncoreText.serif(size: TextSize.headline),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (setlist != null) ...[
              _scope(l10n, setlist),
              const SizedBox(height: 4),
            ],
            if (!_wholeSetlist && _pages.count > 1) ...[
              PagesRow(
                choice: _pages,
                onChanged: (c) => setState(() => _pages = c),
              ),
              const SizedBox(height: 8),
            ],
            Semantics(
              toggled: _markings,
              label: l10n.printIncludeMarkings,
              child: InkWell(
                onTap: toggleMarkings,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.printIncludeMarkings,
                          style: EncoreText.sans(size: TextSize.body),
                        ),
                      ),
                      const SizedBox(width: 12),
                      EncoreSwitch(value: _markings, onTap: toggleMarkings),
                    ],
                  ),
                ),
              ),
            ),
            if (_markings && _layers.offered) ...[
              const SizedBox(height: 8),
              LayerTicks(
                heading: l10n.printLayersHeading,
                choice: _layers,
                onChanged: _setLayers,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l10n.commonCancel,
            style: EncoreText.sans(size: TextSize.body),
          ),
        ),
        TextButton(
          autofocus: true,
          onPressed: _print,
          child: Text(
            l10n.printPages(
              setlist != null && _wholeSetlist
                  ? _pagesIn(setlist)
                  : _pages.length,
            ),
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.amber,
            ),
          ),
        ),
      ],
    );
  }
}
