import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'score_search.dart';

/// Find in score: a slim bar under the top bar with the search field,
/// "2 of 5", ‹ › to step through the matches and ×, then the matches
/// listed by page. Enter steps forward, Shift+Enter back, Escape closes.
/// Choosing a match calls [onHit] (the reader jumps there and outlines
/// it).
class FindBar extends StatefulWidget {
  const FindBar({
    required this.search,
    required this.onHit,
    required this.onClose,
    this.entire,
    this.onScope,
    this.initialQuery = '',
    this.onQuery,
    this.revision,
    super.key,
  });

  final bool? entire;
  final ValueChanged<bool>? onScope;
  final ValueChanged<String>? onQuery;
  final String initialQuery;
  final Object? revision;

  /// Matches for a query.
  final List<FindHit> Function(String query) search;
  final ValueChanged<FindHit> onHit;
  final VoidCallback onClose;

  @override
  State<FindBar> createState() => _FindBarState();
}

class _FindBarState extends State<FindBar> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  List<FindHit> _hits = const [];
  int _current = -1;

  @override
  void initState() {
    super.initState();
    _field.text = widget.initialQuery;
    _hits = widget.search(_field.text);
    // Asked for outright: `autofocus` gives way to whatever already has
    // focus, and the reader keeps focus for its keys and pedals.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(FindBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision == widget.revision &&
        oldWidget.entire == widget.entire) {
      return;
    }
    final selected = _current >= 0 ? _hits[_current] : null;
    _hits = widget.search(_field.text);
    _current = selected == null ? -1 : _hits.indexOf(selected);
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String q) => setState(() {
    widget.onQuery?.call(q);
    _hits = widget.search(q);
    _current = -1;
  });

  void _go(int i) {
    if (_hits.isEmpty) return;
    final next = i % _hits.length;
    setState(() => _current = next < 0 ? next + _hits.length : next);
    widget.onHit(_hits[_current]);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter) {
      final back = HardwareKeyboard.instance.isShiftPressed;
      _go(back && _current < 0 ? -1 : _current + (back ? -1 : 1));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    final query = _field.text.trim();
    return FrostedPanel(
      width: 460,
      radius: 18,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.entire case final all?)
            Wrap(
              children: [
                for (final value in [true, false])
                  ChoiceChip(
                    label: Text(
                      value ? l10n.findEntireSetlist : l10n.findCurrentPiece,
                    ),
                    labelStyle: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w500,
                      color: value == all
                          ? EncoreColors.ink
                          : EncoreColors.textPrimary,
                    ),
                    selectedColor: EncoreColors.amber,
                    checkmarkColor: EncoreColors.ink,
                    selected: value == all,
                    onSelected: (_) => widget.onScope?.call(value),
                  ),
              ],
            ),
          Row(
            children: [
              const SizedBox(width: 8),
              AppIcon(
                TablerIcons.search,
                size: 14,
                color: EncoreColors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Focus(
                  onKeyEvent: _onKey,
                  child: TextField(
                    controller: _field,
                    focusNode: _focus,
                    onChanged: _search,
                    style: EncoreText.sans(size: TextSize.body),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: l10n.findHint,
                      hintStyle: EncoreText.sans(
                        size: TextSize.body,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
              if (query.isNotEmpty)
                Text(
                  _hits.isEmpty
                      ? l10n.findNoMatches
                      : _current < 0
                      ? l10n.findFoundCount(_hits.length)
                      : l10n.findMatchPosition(_current + 1, _hits.length),
                  style: muted,
                ),
              const SizedBox(width: 4),
              _button(
                TablerIcons.chevron_up,
                l10n.findPrevious,
                () => _go(_current < 0 ? -1 : _current - 1),
              ),
              _button(
                TablerIcons.chevron_down,
                l10n.findNext,
                () => _go(_current + 1),
              ),
              _button(TablerIcons.x, l10n.commonClose, widget.onClose),
            ],
          ),
          if (_hits.isNotEmpty) ...[
            Divider(height: 12, color: EncoreColors.divider),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final (i, h) in _hits.indexed) _row(l10n, i, h, muted),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(AppLocalizations l10n, int i, FindHit h, TextStyle muted) => Tap(
    onTap: () => _go(i),
    radius: 10,
    color: i == _current
        ? EncoreColors.amber.withValues(alpha: 0.12)
        : Colors.transparent,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(l10n.findPage(h.page + 1), style: muted),
          ),
          Expanded(
            child: Text(
              h.snippet,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.callout),
            ),
          ),
          Text(h.source.label(l10n), style: muted),
        ],
      ),
    ),
  );

  Widget _button(IconData icon, String tip, VoidCallback onTap) =>
      RoundIconButton(
        icon: icon,
        tooltip: tip,
        size: 34,
        iconSize: 13,
        background: Colors.transparent,
        foreground: EncoreColors.textSecondary,
        onTap: onTap,
      );
}

/// Amber outline around a match on the page, fading out after a moment.
class FindOutline extends StatelessWidget {
  const FindOutline({required this.hit, super.key});

  final FindHit hit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = box.biggest;
        final r = hit.at;
        return Stack(
          children: [
            Positioned(
              left: r.left * s.width - 4,
              top: r.top * s.height - 4,
              width: r.width * s.width + 8,
              height: r.height * s.height + 8,
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(hit),
                  tween: Tween(begin: 1, end: 0.35),
                  duration: const Duration(milliseconds: 1600),
                  builder: (context, t, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      color: EncoreColors.amber.withValues(alpha: 0.18 * t),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: EncoreColors.amber.withValues(alpha: t),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
