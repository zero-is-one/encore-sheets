import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'ink/ink_model.dart';
import 'layer_files.dart';

/// Layers of markings, under the annotation bar: each layer with an eye
/// (show or hide), a radio (the active layer, which new ink goes on) and a
/// ⋯ menu (rename, duplicate, share, delete); then Add layer and Import.
/// Share sends the layer's ink on this score as a `.encorelayer` file;
/// Import adds one as a new layer.
class LayersPopover extends StatefulWidget {
  const LayersPopover({required this.onClose, this.ink, super.key});

  final VoidCallback onClose;

  /// The open score's ink (duplicate, share and import act on it).
  final ScoreInk? ink;

  @override
  State<LayersPopover> createState() => _LayersPopoverState();
}

class _LayersPopoverState extends State<LayersPopover> {
  final _layers = AnnotationSession.layers;

  /// The layer whose ⋯ menu is open, and the one being renamed.
  AnnotationLayer? _menu;
  AnnotationLayer? _renaming;
  String? _note;
  final _rename = TextEditingController();

  @override
  void dispose() {
    _rename.dispose();
    super.dispose();
  }

  void _act(_LayerAction what, AnnotationLayer l) => setState(() {
    _menu = null;
    switch (what) {
      case _LayerAction.rename:
        _renaming = l;
        _rename.text = l.name;
      case _LayerAction.duplicate:
        // Saved, user-renamable name: stays as typed here.
        final copy = AnnotationLayer('${l.name} copy');
        _layers.insert(_layers.indexOf(l) + 1, copy);
        widget.ink?.copyLayer(l.id, copy.id);
      case _LayerAction.share:
        if (widget.ink case final ink?) unawaited(shareLayer(ink, l));
      case _LayerAction.delete:
        if (_layers.length > 1) _delete(l);
    }
  });

  /// Removes [l] at once, with an Undo toast that puts it back in its
  /// place (its ink stays on the pages until then).
  void _delete(AnnotationLayer l) {
    final at = _layers.indexOf(l);
    final active = _layers[AnnotationSession.activeLayer];
    _layers.remove(l);
    AnnotationSession.activeLayer = identical(active, l)
        ? 0
        : _layers.indexOf(active);
    final layers = _layers;
    final ink = widget.ink;
    showUndoToast(context, context.l10n.layersDeleted(l.name), () {
      if (layers.contains(l)) return;
      final now = layers[AnnotationSession.activeLayer];
      layers.insert(at.clamp(0, layers.length), l);
      AnnotationSession.activeLayer = layers.indexOf(
        identical(active, l) ? l : now,
      );
      PrefsStore.save();
      ink?.touch();
      if (mounted) super.setState(() {});
    });
  }

  /// Every change here (visibility, names, the active layer) is saved and
  /// redraws the pages.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _changed();
  }

  void _changed() {
    PrefsStore.save();
    widget.ink?.touch();
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final ink = widget.ink;
    try {
      final json = await pickLayerFile(l10n.layersFileType);
      if (json == null || ink == null || !mounted) return;
      // Saved, user-renamable name: the fallback stays in English.
      final layer = AnnotationLayer(json['name'] as String? ?? 'Imported');
      ink.importLayer(json, layer.id);
      setState(() {
        _layers.add(layer);
        _note = l10n.layersImported(layer.name);
      });
      _changed();
    } on Object {
      if (mounted) setState(() => _note = l10n.layersImportInvalid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: 320,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Text(
                  l10n.layersTitle,
                  style: EncoreText.label(
                    size: 11,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              ),
              const Spacer(),
              RoundIconButton(
                icon: TablerIcons.x,
                tooltip: l10n.commonClose,
                size: 30,
                background: Colors.transparent,
                onTap: widget.onClose,
              ),
            ],
          ),
          for (final (i, l) in _layers.indexed) ...[
            _row(i, l),
            if (identical(_menu, l)) _menuRow(l),
          ],
          if (_note case final n?)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                n,
                style: EncoreText.sans(size: 12, color: EncoreColors.amber),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: SoftButton(
                  icon: TablerIcons.plus,
                  label: l10n.layersAdd,
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: () => setState(() {
                    // Saved, user-renamable name: stays in English.
                    _layers.add(AnnotationLayer('Layer ${_layers.length + 1}'));
                    AnnotationSession.activeLayer = _layers.length - 1;
                  }),
                ),
              ),
              Expanded(
                child: SoftButton(
                  icon: TablerIcons.file_import,
                  label: l10n.layersImport,
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: _import,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(int i, AnnotationLayer l) {
    final active = AnnotationSession.activeLayer == i;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          RoundIconButton(
            icon: l.visible ? TablerIcons.eye : TablerIcons.eye_off,
            tooltip: l.visible
                ? context.l10n.layersHide(l.name)
                : context.l10n.layersShow(l.name),
            size: 34,
            iconSize: 14,
            background: Colors.transparent,
            foreground: l.visible ? Colors.white : EncoreColors.white(0.35),
            onTap: () => setState(() => l.visible = !l.visible),
          ),
          Expanded(
            child: identical(_renaming, l)
                ? TextField(
                    autofocus: true,
                    controller: _rename,
                    style: EncoreText.sans(size: 13.5),
                    decoration: const InputDecoration(isDense: true),
                    onSubmitted: (v) => setState(() {
                      if (v.trim().isNotEmpty) l.name = v.trim();
                      _renaming = null;
                    }),
                  )
                : Tap(
                    onTap: () =>
                        setState(() => AnnotationSession.activeLayer = i),
                    radius: 8,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            active
                                ? TablerIcons.circle_dot_filled
                                : TablerIcons.circle,
                            size: 14,
                            color: active
                                ? EncoreColors.amber
                                : EncoreColors.white(0.4),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EncoreText.sans(
                                size: 13.5,
                                color: l.visible
                                    ? Colors.white
                                    : EncoreColors.white(0.45),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          RoundIconButton(
            icon: TablerIcons.dots,
            tooltip: context.l10n.commonMore,
            size: 34,
            iconSize: 14,
            background: Colors.transparent,
            foreground: EncoreColors.white(0.6),
            onTap: () => setState(() => _menu = identical(_menu, l) ? null : l),
          ),
        ],
      ),
    );
  }

  Widget _menuRow(AnnotationLayer l) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 34, bottom: 6),
    child: Wrap(
      spacing: 6,
      children: [
        for (final what in _LayerAction.values)
          SoftButton(
            label: what.label(context.l10n),
            height: 30,
            radius: 8,
            fontSize: 12,
            horizontal: 10,
            onTap: () => _act(what, l),
          ),
      ],
    ),
  );
}

/// The ⋯ menu of a layer.
enum _LayerAction {
  rename,
  duplicate,
  share,
  delete;

  String label(AppLocalizations l10n) => switch (this) {
    rename => l10n.commonRename,
    duplicate => l10n.commonDuplicate,
    share => l10n.commonShare,
    delete => l10n.commonDelete,
  };
}
