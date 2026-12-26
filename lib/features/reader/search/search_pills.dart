import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'recent_searches.dart';

/// The searches, tools and settings used lately, newest first, as pills on
/// one line. Those that don't fit fold into a last "+N" pill, which shows
/// them all, wrapping onto more lines. A past search is outlined, with a
/// clock; a tool or setting is filled, a tool's icon amber, and a switch
/// that's on carries an amber dot.
class SearchPills extends StatefulWidget {
  const SearchPills({required this.picks, required this.onPick, super.key});

  final List<RecentPick> picks;

  /// A pill was tapped; the context is the pill's, for a menu to open at.
  final void Function(BuildContext pill, RecentPick pick) onPick;

  @override
  State<SearchPills> createState() => _SearchPillsState();
}

class _SearchPillsState extends State<SearchPills> {
  /// "+N" was tapped: every pill shows.
  bool _all = false;

  static const _gap = 6.0;
  static const _height = 32.0;
  static const _pad = 12.0;
  static const _iconGap = 6.0;
  static const _iconSize = 12.0;

  static TextStyle get _style =>
      EncoreText.sans(size: TextSize.callout, color: EncoreColors.textPrimary);

  String _label(AppLocalizations l10n, RecentPick p) =>
      p.query ?? p.tool?.label(l10n) ?? p.setting!.label(l10n);

  bool _dot(RecentPick p) => p.setting?.on ?? false;

  /// [text]'s pill width, as [_Pill] lays it out.
  double _width(BuildContext context, String text, {bool dot = false}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    // Padding, border, icon (drawn 1.2× its size) and gaps; a little spare
    // so rounding never pushes the last pill over the edge.
    return 2 * _pad +
        2 +
        _iconSize * 1.2 +
        _iconGap +
        width +
        (dot ? 6 + _iconGap : 0) +
        1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picks = widget.picks;
    if (picks.isEmpty) return const SizedBox.shrink();
    Widget pill(RecentPick p) => _Pill(
      pick: p,
      label: _label(l10n, p),
      dot: _dot(p),
      onTap: (pill) => widget.onPick(pill, p),
    );
    if (_all) {
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [for (final p in picks) pill(p)],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        // As many as fit, leaving room for "+N" when some don't.
        final widths = [
          for (final p in picks) _width(context, _label(l10n, p), dot: _dot(p)),
        ];
        var shown = 0;
        var used = 0.0;
        for (final (i, w) in widths.indexed) {
          final rest = picks.length - i - 1;
          final more = rest == 0
              ? 0.0
              : _gap + _width(context, l10n.searchMorePills(rest));
          if (used + w + more > box.maxWidth) break;
          used += w + _gap;
          shown++;
        }
        final hidden = picks.length - shown;
        return SizedBox(
          height: _height,
          child: Row(
            spacing: _gap,
            children: [
              for (final p in picks.take(shown)) pill(p),
              if (hidden > 0)
                Flexible(
                  child: _More(
                    label: l10n.searchMorePills(hidden),
                    onTap: () => setState(() => _all = true),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.pick,
    required this.label,
    required this.dot,
    required this.onTap,
  });

  final RecentPick pick;
  final String label;
  final bool dot;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) {
    final search = pick.query != null;
    final icon = pick.tool?.icon ?? pick.setting?.icon ?? TablerIcons.history;
    return Tap(
      onTap: () => onTap(context),
      radius: _SearchPillsState._height / 2,
      color: search ? Colors.transparent : EncoreColors.fillRaised,
      border: Border.all(
        color: search ? EncoreColors.fillStrong : EncoreColors.border,
      ),
      child: SizedBox(
        height: _SearchPillsState._height,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _SearchPillsState._pad,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: EncoreColors.amber,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: _SearchPillsState._iconGap),
              ],
              AppIcon(
                icon,
                size: _SearchPillsState._iconSize,
                color: pick.tool != null
                    ? EncoreColors.textSecondary
                    : EncoreColors.textMuted,
              ),
              const SizedBox(width: _SearchPillsState._iconGap),
              Text(label, maxLines: 1, style: _SearchPillsState._style),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "+N" pill: shows every pill.
class _More extends StatelessWidget {
  const _More({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: _SearchPillsState._height / 2,
    border: Border.all(color: EncoreColors.border),
    child: SizedBox(
      height: _SearchPillsState._height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      ),
    ),
  );
}
