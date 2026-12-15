import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../templates.dart';
import '../paper.dart';
import 'paper_picture.dart';

/// The papers as pictures of their pages: the app's, then the user's
/// [own] and a tile that adds one.
class PaperGrid extends StatelessWidget {
  const PaperGrid({
    required this.own,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
    required this.onRename,
    required this.onRemove,
    super.key,
  });

  final List<OwnPaper> own;

  /// [Paper.key] of the chosen one.
  final String selected;
  final ValueChanged<Paper> onSelect;

  /// Null while a PDF is being added.
  final VoidCallback? onAdd;
  final ValueChanged<OwnPaper> onRename;
  final ValueChanged<OwnPaper> onRemove;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / 125).floor().clamp(2, 4);
        // A hair less, so rounding never wraps the last one.
        final width = (box.maxWidth - _gap * (columns - 1)) / columns - 0.01;
        Widget rows(List<Widget> tiles) => Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading(l10n.blankPaperBuiltIn),
            rows([
              for (final t in ScoreTemplate.values)
                _tile(BuiltInPaper(t), t.label(l10n), t.detail(l10n)),
            ]),
            const SizedBox(height: 14),
            _heading(l10n.blankPaperYours),
            rows([
              for (final p in own) _ownTile(l10n, p),
              _AddTile(onTap: onAdd),
            ]),
          ],
        );
      },
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
    child: Text(
      text.toUpperCase(),
      style: EncoreText.label(color: EncoreColors.textLabel),
    ),
  );

  Widget _tile(Paper p, String name, String detail) => _PaperTile(
    picture: PaperPicture(p),
    name: name,
    detail: detail,
    selected: p.key == selected,
    onTap: () => onSelect(p),
  );

  Widget _ownTile(AppLocalizations l10n, OwnPaper p) {
    final added = l10n.blankPaperAdded(
      DateFormat.MMMd(l10n.localeName).format(p.addedAt.toLocal()),
    );
    return Stack(
      key: ValueKey(p.uid),
      children: [
        _tile(
          p,
          p.name,
          p.pages > 1 ? '${l10n.commonPageCount(p.pages)} · $added' : added,
        ),
        PositionedDirectional(top: 4, end: 4, child: _menu(l10n, p)),
      ],
    );
  }

  Widget _menu(AppLocalizations l10n, OwnPaper p) =>
      PopupMenuButton<VoidCallback>(
        tooltip: l10n.blankPaperOptions(p.name),
        color: EncoreColors.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: EncoreColors.border),
        ),
        onSelected: (run) => run(),
        itemBuilder: (context) => [
          PopupMenuItem(
            height: 44,
            value: () => onRename(p),
            child: Text(
              l10n.commonRename,
              style: EncoreText.sans(size: TextSize.callout),
            ),
          ),
          PopupMenuItem(
            height: 44,
            value: () => onRemove(p),
            child: Text(
              l10n.commonRemove,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.rose,
              ),
            ),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: EncoreColors.scrim,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: AppIcon(TablerIcons.dots, size: 16, color: Colors.white),
            ),
          ),
        ),
      );
}

/// A paper's page with its name under it, edged in amber when chosen.
class _PaperTile extends StatelessWidget {
  const _PaperTile({
    required this.picture,
    required this.name,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final Widget picture;
  final String name;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    selected: selected,
    radius: 12,
    color: selected
        ? EncoreColors.amber.withValues(alpha: 0.12)
        : Colors.transparent,
    border: Border.all(
      color: selected ? EncoreColors.amber : Colors.transparent,
      width: 2,
    ),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [picture, const SizedBox(height: 8), _TileText(name, detail)],
      ),
    ),
  );
}

class _TileText extends StatelessWidget {
  const _TileText(this.name, this.detail, {this.color = Colors.white});

  final String name;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.footnote,
          weight: FontWeight.w600,
          color: color,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        detail,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.caption,
          color: EncoreColors.textMuted,
        ),
      ),
    ],
  );
}

/// "Add your PDF", where the next own paper will be.
class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Tap(
      onTap: onTap,
      radius: 12,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: PaperPicture.aspect,
              child: DashedBox(
                radius: 8,
                color: EncoreColors.amber,
                child: Center(
                  child: onTap == null
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: EncoreColors.amber,
                          ),
                        )
                      : const AppIcon(
                          TablerIcons.plus,
                          size: 24,
                          color: EncoreColors.amber,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _TileText(
              l10n.blankPaperAdd,
              l10n.blankPaperAddDetail,
              color: EncoreColors.amber,
            ),
          ],
        ),
      ),
    );
  }
}
