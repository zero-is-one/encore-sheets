import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../../core/widgets/floating_card.dart';
import '../../settings/prefs_store.dart';
import '../annotation_session.dart';
import '../ink/ink_model.dart';
import 'layer_moves.dart';
import 'layers_window_prefs.dart';
import 'score_layers.dart';

/// A small window over the page that stays while marking up
/// ([LayersWindowPrefs]): the open score's layers, to pick the one drawn on
/// and to show or hide them. Folded, it's only the name of the layer drawn
/// on. Adding, renaming and the rest are in the Layers list.
///
/// Its parent rebuilds it as [ink] changes.
class LayersWindow extends StatelessWidget {
  const LayersWindow({required this.ink, required this.insets, super.key});

  final ScoreInk ink;

  /// Room it leaves at each edge, for the rail.
  final EdgeInsets insets;

  static const _width = 208.0;

  /// Makes a change to the window, and saves it.
  void _set(void Function(LayersWindowPrefs p) change) {
    change(LayersWindowPrefs.shared);
    PrefsStore.save();
  }

  void _pick(AnnotationLayer l) {
    SharedLayers.chosen = l.id;
    PrefsStore.save();
    ink.touch();
  }

  void _toggle(AnnotationLayer l) {
    l.visible = !l.visible;
    if (ink.owns(l)) ink.saveLayers();
    PrefsStore.save();
    // The layer may be every score's, and another piece shows beside this.
    ScoreInk.touchAll();
    AnnotationSession.layersChanged();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LayersWindowPrefs.shared,
    builder: (context, _) {
      final prefs = LayersWindowPrefs.shared;
      if (!prefs.open) return const SizedBox.expand();
      final ltr = Directionality.of(context) == TextDirection.ltr;
      return FloatingCard(
        place: prefs.place ?? Offset(ltr ? 0 : 1, 0),
        insets: insets,
        onMove: prefs.moveTo,
        onDropped: PrefsStore.save,
        child: prefs.folded ? _tag(context) : _list(context),
      );
    },
  );

  Widget _tag(BuildContext context) {
    final l10n = context.l10n;
    final layer = ink.activeLayer;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: FrostedPanel(
        radius: 22,
        padding: EdgeInsets.zero,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Grip(),
            Flexible(
              child: Tap(
                onTap: () => _set((p) => p.fold(on: false)),
                radius: 10,
                tooltip: l10n.layersWindowUnfold,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // New markings don't go on a hidden layer.
                      if (!layer.visible) ...[
                        AppIcon(
                          TablerIcons.eye_off,
                          size: 14,
                          color: EncoreColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(child: _name(layer, active: true)),
                      const SizedBox(width: 4),
                      const AppIcon(
                        TablerIcons.chevron_down,
                        size: 13,
                        color: EncoreColors.amber,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _close(l10n),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final l10n = context.l10n;
    // Gives a score with no layers at all one, before the lists are read.
    final active = ink.activeLayer;
    final own = ink.ownLayers;
    return FrostedPanel(
      width: _width,
      radius: 14,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Grip(),
              Expanded(
                child: Text(
                  l10n.annotationLayers,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              RoundIconButton(
                icon: TablerIcons.chevron_up,
                tooltip: l10n.layersWindowFold,
                size: 40,
                iconSize: 15,
                background: Colors.transparent,
                foreground: EncoreColors.textSecondary,
                onTap: () => _set((p) => p.fold(on: true)),
              ),
              _close(l10n),
            ],
          ),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                children: [
                  for (final l in own) _row(l10n, l, active: l == active),
                  if (own.isNotEmpty && SharedLayers.all.isNotEmpty)
                    Divider(
                      height: 7,
                      thickness: 1,
                      indent: 8,
                      endIndent: 8,
                      color: EncoreColors.border,
                    ),
                  for (final l in SharedLayers.all)
                    _row(l10n, l, active: l == active),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    AppLocalizations l10n,
    AnnotationLayer l, {
    required bool active,
  }) => DecoratedBox(
    key: ValueKey(l.id),
    decoration: BoxDecoration(
      color: active
          ? EncoreColors.amber.withValues(alpha: 0.13)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: Tap(
            onTap: () => _pick(l),
            radius: 10,
            selected: active,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: AlignmentDirectional.centerStart,
              child: _name(l, active: active),
            ),
          ),
        ),
        RoundIconButton(
          icon: l.visible ? TablerIcons.eye : TablerIcons.eye_off,
          tooltip: l.visible
              ? l10n.layersHide(l.name)
              : l10n.layersShow(l.name),
          size: 40,
          iconSize: 15,
          background: Colors.transparent,
          foreground: l.visible ? Colors.white : EncoreColors.iconFaint,
          onTap: () => _toggle(l),
        ),
      ],
    ),
  );

  static Widget _name(AnnotationLayer l, {required bool active}) => Text(
    l.name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.callout,
      weight: active ? FontWeight.w600 : FontWeight.w400,
      color: !l.visible
          ? EncoreColors.textMuted
          : active
          ? EncoreColors.amber
          : Colors.white,
    ),
  );

  Widget _close(AppLocalizations l10n) => RoundIconButton(
    icon: TablerIcons.x,
    tooltip: l10n.commonClose,
    size: 40,
    iconSize: 14,
    background: Colors.transparent,
    foreground: EncoreColors.textSecondary,
    onTap: () => _set((p) => p.show(on: false)),
  );
}

/// The dots that say the window drags (all of it does).
class _Grip extends StatelessWidget {
  const _Grip();

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.move,
    child: SizedBox(
      width: 28,
      height: 40,
      child: Center(
        child: AppIcon(
          TablerIcons.grip_vertical,
          size: 14,
          color: EncoreColors.iconFaint,
        ),
      ),
    ),
  );
}
