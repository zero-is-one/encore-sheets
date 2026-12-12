import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';

/// What to print: the whole setlist or just the score, and with markings
/// or clean.
typedef PrintChoice = ({bool wholeSetlist, bool markings});

/// Asks whether to print [score] or all of [setlist] (which contains it),
/// with or without markings; null when cancelled.
Future<PrintChoice?> askPrintChoice(
  BuildContext context, {
  required Score score,
  required Setlist setlist,
}) => showDialog<PrintChoice>(
  context: context,
  builder: (_) => _PrintChoiceDialog(score: score, setlist: setlist),
);

class _PrintChoiceDialog extends StatefulWidget {
  const _PrintChoiceDialog({required this.score, required this.setlist});

  final Score score;
  final Setlist setlist;

  @override
  State<_PrintChoiceDialog> createState() => _PrintChoiceDialogState();
}

class _PrintChoiceDialogState extends State<_PrintChoiceDialog> {
  bool _wholeSetlist = false;
  bool _markings = true;

  void _print() =>
      Navigator.of(context)
          .pop((wholeSetlist: _wholeSetlist, markings: _markings));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scores = widget.setlist.scores;
    final pages = scores.fold(0, (n, s) => n + s.pages);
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
    void toggleMarkings() => setState(() => _markings = !_markings);
    return AlertDialog(
      backgroundColor: EncoreColors.ink,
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
            RadioGroup<bool>(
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
                    '${widget.setlist.name} · '
                    '${l10n.commonScoreCount(scores.length)} · '
                    '${l10n.commonPageCount(pages)}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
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
            l10n.printAction,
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
