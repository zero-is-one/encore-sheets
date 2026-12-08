import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../ink/ink_model.dart';
import '../ink/ink_selection_actions.dart';
import '../toolbar_parts.dart';
import 'tool_settings.dart';

/// Select's options: one slim strip of icons beside the rail. Ink or
/// Printed music, then (for ink) Box or Lasso; with ink chosen, Copy, Cut,
/// Delete, Save as stamp and a color dot that opens swatches to recolor
/// it. A caption under the strip says what to do: how to paste always,
/// how to select and move only until a selection has been moved once.
class SelectOptions extends StatefulWidget {
  const SelectOptions({required this.session, super.key});

  final AnnotationSession session;

  @override
  State<SelectOptions> createState() => _SelectOptionsState();
}

class _SelectOptionsState extends State<SelectOptions> {
  /// The recolor swatches show under the strip.
  bool _swatches = false;

  AnnotationSession get _s => widget.session;

  /// The ink chosen, or null when there is none.
  List<InkItem>? get _chosen {
    final ink = _s.ink;
    final page = _s.inkPage;
    if (_s.printed || ink == null || page == null) return null;
    final items = ink.on(page);
    final chosen = [
      for (final n in _s.inkSelection)
        if (n < items.length) items[n],
    ];
    return chosen.isEmpty ? null : chosen;
  }

  void _setPage(List<InkItem> Function(List<InkItem> items) change) {
    final ink = _s.ink;
    final page = _s.inkPage;
    if (ink == null || page == null) return;
    ink.setPage(page, change(ink.on(page)));
  }

  void _remove() {
    _setPage(
      (items) => [
        for (final (n, i) in items.indexed)
          if (!_s.inkSelection.contains(n)) i,
      ],
    );
    _s.update(() => _s.inkSelection = {});
  }

  void _recolor(Color c) => _setPage(
    (items) => [
      for (final (n, i) in items.indexed)
        _s.inkSelection.contains(n) ? i.recoloured(c) : i,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = _s;
    final t = ToolSettings.shared;
    final chosen = _chosen;
    if (chosen == null) _swatches = false;
    final hint = _hint(l10n, t, picked: chosen != null);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FrostedPanel(
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ToolbarButton(
                    icon: TablerIcons.pencil,
                    tooltip: l10n.annotationSelectInk,
                    selected: !s.printed,
                    onTap: () => _printed(false),
                  ),
                  ToolbarButton(
                    icon: TablerIcons.music,
                    tooltip: l10n.annotationSelectPrinted,
                    selected: s.printed,
                    onTap: () => _printed(true),
                  ),
                  if (!s.printed) ...[
                    const ToolbarDivider(),
                    ToolbarButton(
                      icon: TablerIcons.marquee,
                      tooltip: l10n.annotationSelectBox,
                      selected: !t.lasso,
                      onTap: () => t.set(() => t.lasso = false),
                    ),
                    ToolbarButton(
                      icon: TablerIcons.lasso,
                      tooltip: l10n.annotationSelectLasso,
                      selected: t.lasso,
                      onTap: () => t.set(() => t.lasso = true),
                    ),
                  ],
                  if (chosen != null) ...[
                    const ToolbarDivider(),
                    ..._actions(context, chosen),
                  ],
                ],
              ),
              if (_swatches && chosen != null) _swatchRow(chosen),
            ],
          ),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: _Caption(hint),
          ),
      ],
    );
  }

  void _printed(bool on) => _s.update(() {
    _s.printed = on;
    _s.selection = null;
  });

  List<Widget> _actions(BuildContext context, List<InkItem> chosen) {
    final l10n = context.l10n;
    final s = _s;
    return [
      ToolbarButton(
        icon: TablerIcons.copy,
        tooltip: l10n.annotationSelectionCopy,
        onTap: () => s.update(() {
          s.copiedInk = chosen;
          s.inkSelection = {};
        }),
      ),
      ToolbarButton(
        icon: TablerIcons.scissors,
        tooltip: l10n.annotationSelectionCut,
        onTap: () {
          s.update(() => s.copiedInk = chosen);
          _remove();
        },
      ),
      ToolbarButton(
        icon: TablerIcons.trash,
        tooltip: l10n.commonDelete,
        color: EncoreColors.rose,
        onTap: _remove,
      ),
      ToolbarButton(
        icon: TablerIcons.rubber_stamp,
        tooltip: l10n.annotationSaveAsStamp,
        onTap: () => unawaited(saveAsStamp(context, s, chosen)),
      ),
      ToolbarButton(
        tooltip: l10n.annotationSelectionRecolor,
        selected: _swatches,
        glyph: (_) => _Swatch(chosen.first.color, size: 20),
        onTap: () => setState(() => _swatches = !_swatches),
      ),
    ];
  }

  /// The quick colors, then the newest of My colors not among them.
  Widget _swatchRow(List<InkItem> chosen) {
    final quick = {for (final c in quickColors) c.toARGB32()};
    final colors = [
      ...quickColors,
      ...ToolSettings.shared.myColors
          .where((c) => !quick.contains(c.toARGB32()))
          .take(5),
    ];
    final now = chosen.first.color.toARGB32();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in colors)
            ColorDot(
              color: c,
              selected: c.toARGB32() == now,
              onTap: () => _recolor(c),
            ),
        ],
      ),
    );
  }

  /// What the caption under the strip says, if anything.
  String? _hint(AppLocalizations l10n, ToolSettings t, {required bool picked}) {
    final s = _s;
    if (s.copied != null) return l10n.annotationSelectPrintedCopied;
    if (s.printed) return l10n.annotationSelectPrintedHint;
    if (s.copiedInk != null) return l10n.annotationSelectInkCopied;
    if (t.selectHintSeen) return null;
    if (picked) return l10n.annotationSelectInkMoveHint;
    return t.lasso
        ? l10n.annotationSelectInkLassoHint
        : l10n.annotationSelectInkHint;
  }
}

/// A filled circle in [color], ringed in faint white.
class _Swatch extends StatelessWidget {
  const _Swatch(this.color, {required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: EncoreColors.white(0.6), width: 1.5),
    ),
  );
}

/// The short line of help under the strip.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 320),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          text,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.8)),
        ),
      ),
    ),
  );
}
