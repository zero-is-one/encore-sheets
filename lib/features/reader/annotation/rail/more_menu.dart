import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../settings/prefs_store.dart';
import '../annotation_session.dart';
import '../ink/ink_model.dart';
import '../layers/layers_window_prefs.dart';
import '../layers/score_layers.dart';
import '../toolbar_parts.dart';
import 'rail_prefs.dart';

/// Whether 1-based [page] has any ink to clear.
bool pageHasInk(AnnotationSession s, int page) =>
    s.ink?.on(page - 1).isNotEmpty ?? false;

/// Clears 1-based [page]'s ink as one undoable step, then shows a
/// "Page cleared" toast whose Undo brings it back.
void clearInkPage(BuildContext context, AnnotationSession s, int page) {
  final ink = s.ink;
  if (ink == null) return;
  // The note being typed is cleared too, rather than put back when it ends.
  s
    ..finishText(select: false)
    ..eraseTo(ink, page - 1, const []);
  final step = ink.lastStep;
  showUndoToast(context, context.l10n.annotationPageCleared, () {
    s.finishText(select: false);
    final now = ScoreInk.of(ink.id);
    // The latest step still: undone as any other, going to its page.
    if (s.ink?.id == ink.id && now.lastStep == step) {
      s.undo();
    } else {
      final before = now.on(page - 1);
      now.takeBackRemoval(step);
      // It went under the ink drawn since, which may be chosen.
      if (identical(s.ink, now) && s.inkPage == page - 1) {
        s.keepSelection(before, now.on(page - 1));
      }
    }
  });
}

/// The rail's More menu: the tools left off the rail, then Ruler and
/// Layers (unless they're on the rail), the Layers window, Clear page and
/// Customize toolbar.
class MoreMenu extends StatelessWidget {
  const MoreMenu({required this.session, required this.page, super.key});

  final AnnotationSession session;

  /// 1-based page being annotated.
  final int page;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final prefs = RailPrefs.shared;
    final off = [
      for (final t in AnnotationTool.values)
        if (!prefs.shows(t)) t,
    ];
    final layer = s.ink?.activeLayer.name ?? '';
    final window = LayersWindowPrefs.shared;
    return FrostedPanel(
      width: 240,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in off)
            MenuRow(
              icon: t.icon,
              glyph: t.icon == null ? '♭' : null,
              label: t.label(l10n),
              selected: s.tool == t,
              onTap: () {
                s.closePopovers();
                s.choose(t);
              },
            ),
          if (off.isNotEmpty) const MenuDivider(),
          if (!prefs.showsExtra(RailExtra.ruler))
            MenuRow(
              icon: RailExtra.ruler.icon,
              label: RailExtra.ruler.label(l10n),
              trailing: s.ruler ? l10n.commonOn : l10n.commonOff,
              onTap: () => s.update(() => s.ruler = !s.ruler),
            ),
          if (!prefs.showsExtra(RailExtra.layers))
            MenuRow(
              icon: RailExtra.layers.icon,
              label: RailExtra.layers.label(l10n),
              trailing: layer,
              onTap: s.openLayers,
            ),
          MenuRow(
            icon: TablerIcons.picture_in_picture,
            label: l10n.layersWindow,
            trailing: window.open ? l10n.commonOn : l10n.commonOff,
            onTap: () {
              window.show(on: !window.open);
              PrefsStore.save();
              s.update(s.closePopovers);
            },
          ),
          MenuRow(
            icon: TablerIcons.trash,
            label: l10n.annotationClearPage,
            trailing: l10n.bookmarkPage(page),
            onTap: pageHasInk(s, page)
                ? () {
                    clearInkPage(context, s, page);
                    s.update(s.closePopovers);
                  }
                : null,
          ),
          const MenuDivider(),
          MenuRow(
            icon: TablerIcons.adjustments_horizontal,
            label: l10n.annotationCustomize,
            onTap: () => s.update(() {
              s.closePopovers();
              s.customizing = true;
            }),
          ),
        ],
      ),
    );
  }
}

/// Customize toolbar: tick the tools, then the extras (Ruler, Layers),
/// the rail carries. Ticked off, one moves to More; the last tool can't
/// be taken off.
class CustomizeRail extends StatelessWidget {
  const CustomizeRail({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prefs = RailPrefs.shared;
    return FrostedPanel(
      width: 260,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
            child: Text(
              l10n.annotationCustomize,
              style: EncoreText.sans(
                size: TextSize.body,
                weight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            child: Text(
              l10n.annotationCustomizeHint,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
          for (final t in AnnotationTool.values)
            MenuRow(
              icon: t.icon,
              glyph: t.icon == null ? '♭' : null,
              label: t.label(l10n),
              check: prefs.shows(t),
              onTap: () {
                prefs.toggle(t);
                PrefsStore.save();
              },
            ),
          const MenuDivider(),
          for (final e in RailExtra.values)
            MenuRow(
              icon: e.icon,
              label: e.label(l10n),
              check: prefs.showsExtra(e),
              onTap: () {
                prefs.toggleExtra(e);
                PrefsStore.save();
              },
            ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ToolbarPill(
              label: l10n.commonDone,
              primary: true,
              onTap: () => session.update(() => session.customizing = false),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row in a rail menu: an icon (or [glyph]), a label, and on the end a
/// note ([trailing]) or a tick box ([check]). Gray and inert with no
/// [onTap].
class MenuRow extends StatelessWidget {
  const MenuRow({
    required this.label,
    required this.onTap,
    this.icon,
    this.glyph,
    this.trailing,
    this.check,
    this.selected = false,
    super.key,
  });

  final IconData? icon;
  final String? glyph;
  final String label;
  final String? trailing;
  final bool? check;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null
        ? EncoreColors.disabledText
        : selected
        ? EncoreColors.amber
        : Colors.white;
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: Center(
                  child: glyph != null
                      ? Text(
                          glyph!,
                          style: EncoreText.serif(
                            size: TextSize.headline,
                            height: 1,
                            color: fg,
                          ),
                        )
                      : AppIcon(icon!, size: 16, color: fg),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: TextSize.body, color: fg),
                ),
              ),
              if (trailing case final t?)
                ConstrainedBox(
                  // A layer's name can be long.
                  constraints: const BoxConstraints(maxWidth: 100),
                  child: Text(
                    t,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
              if (check case final c?)
                AppIcon(
                  c ? TablerIcons.square_check : TablerIcons.square,
                  size: 18,
                  color: c ? EncoreColors.amber : EncoreColors.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin rule between groups in a rail menu.
class MenuDivider extends StatelessWidget {
  const MenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    color: EncoreColors.fillRaised,
  );
}
