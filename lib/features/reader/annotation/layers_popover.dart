import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/unsaved_work.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/pages/ask_passcode.dart';
import '../settings/prefs_store.dart';
import '../settings/restrictions.dart';
import 'annotation_session.dart';
import 'ink/ink_model.dart';
import 'layer_files.dart';
import 'layers/layer_moves.dart';
import 'layers/layer_row.dart';
import 'layers/score_layers.dart';

/// Layers of markings, under the annotation bar, in two groups: This
/// score, the open score's own, and Every score, shared by them all. Each
/// has a plus button. A layer has an eye (show or hide), its name (tap to
/// put new ink on it), a ⋯ menu and a grip: dragged, or with the arrow
/// keys, it reorders the layer or takes it to the other group. The top
/// layer is drawn over the others. Share sends a layer's ink on this score
/// as a `.encorelayer` file; Import adds one to This score.
class LayersPopover extends StatefulWidget {
  const LayersPopover({required this.onClose, required this.ink, super.key});

  final VoidCallback onClose;

  /// The open score's ink, and its own layers.
  final ScoreInk ink;

  @override
  State<LayersPopover> createState() => _LayersPopoverState();
}

class _LayersPopoverState extends State<LayersPopover> {
  ScoreInk get _ink => widget.ink;

  /// The layer whose ⋯ menu is open, and the one being renamed.
  AnnotationLayer? _menu;
  AnnotationLayer? _renaming;
  String? _note;
  final _rename = TextEditingController();

  /// The grips' focus, by layer, so an arrow key can be pressed again
  /// after its layer moved.
  final _grips = <AnnotationLayer, FocusNode>{};

  @override
  void initState() {
    super.initState();
    UnsavedWork.savers.add(_saveNow);
  }

  /// A name still being typed is kept when the app closes.
  Future<bool>? _saveNow() {
    _commitRename();
    return null;
  }

  @override
  void didUpdateWidget(LayersPopover old) {
    super.didUpdateWidget(old);
    if (old.ink == widget.ink) return;
    _menu = null;
    _renaming = null;
    _note = null;
  }

  @override
  void dispose() {
    UnsavedWork.savers.remove(_saveNow);
    _rename.dispose();
    for (final f in _grips.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Makes a change to the layers: saves it and redraws the pages.
  void _change(VoidCallback change) {
    change();
    _changed();
    if (mounted) setState(() {});
  }

  /// Every piece showing is redrawn: the layer may be every score's.
  static void _changed() {
    PrefsStore.save();
    ScoreInk.touchAll();
    AnnotationSession.layersChanged();
  }

  /// Shows [message] with an Undo that runs [undo].
  void _offerUndo(String message, VoidCallback undo) {
    showUndoToast(context, message, () {
      undo();
      _changed();
      if (mounted) setState(() {});
    });
  }

  void _act(_LayerAction what, AnnotationLayer l) {
    setState(() => _menu = null);
    switch (what) {
      case _LayerAction.move:
        _place(l, own: !_ink.owns(l), at: _ink.owns(l) ? 0 : null);
      case _LayerAction.rename:
        _startRename(l);
      case _LayerAction.duplicate:
        _change(() => _ink.duplicateLayer(l));
      case _LayerAction.share:
        unawaited(_share(l));
      case _LayerAction.delete:
        void Function()? undo;
        _change(() => undo = _ink.deleteLayer(l));
        if (undo case final undo?) {
          _offerUndo(context.l10n.layersDeleted(l.name), undo);
        }
    }
  }

  void _add({required bool own}) {
    _commitRename();
    late final AnnotationLayer l;
    _change(() => l = _ink.addLayer(own: own));
    _menu = null;
    _note = null;
    _startRename(l);
  }

  void _startRename(AnnotationLayer l) => setState(() {
    _renaming = l;
    _rename.text = l.name;
    _rename.selection = TextSelection(
      baseOffset: 0,
      extentOffset: l.name.length,
    );
  });

  void _commitRename() {
    final l = _renaming;
    if (l == null) return;
    final name = _rename.text.trim();
    _renaming = null;
    _change(() {
      if (name.isEmpty || name == l.name) return;
      l.name = name;
      if (_ink.owns(l)) _ink.saveLayers();
    });
  }

  void _toggle(AnnotationLayer l) => _change(() {
    l.visible = !l.visible;
    if (_ink.owns(l)) _ink.saveLayers();
  });

  /// Puts [l] in a group at [at] (null: at its end); one that changes
  /// group says so, with an Undo.
  AnnotationLayer _place(AnnotationLayer l, {required bool own, int? at}) {
    final moves = _ink.owns(l) != own;
    final group = own ? _ink.ownLayers : SharedLayers.all;
    late final LayerChange done;
    _change(() => done = _ink.placeLayer(l, own: own, at: at ?? group.length));
    if (_grips.remove(l) case final f?) _grips[done.layer] = f;
    if (!moves) return done.layer;
    final l10n = context.l10n;
    _offerUndo(
      own
          ? l10n.layersNowThisScore(l.name, done.copies)
          : l10n.layersNowEveryScore(l.name),
      done.undo,
    );
    return done.layer;
  }

  /// An arrow key on [l]'s grip: one place up (-1) or down, and from the
  /// end of one group into the other.
  void _step(AnnotationLayer l, int by) {
    final own = _ink.owns(l);
    final group = own ? _ink.ownLayers : SharedLayers.all;
    final to = group.indexOf(l) + by;
    final AnnotationLayer now;
    if (to >= 0 && to < group.length) {
      now = _place(l, own: own, at: to);
    } else if (own && by > 0) {
      now = _place(l, own: false, at: 0);
    } else if (!own && by < 0) {
      now = _place(l, own: true);
    } else {
      return;
    }
    // Its row is built anew in its new place.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _grips[now]?.requestFocus();
    });
  }

  /// The list as it shows: each group's heading (null), then its layers.
  List<AnnotationLayer?> get _entries => [
    null,
    ..._ink.ownLayers,
    null,
    ...SharedLayers.all,
  ];

  /// Entry [from] was dropped at [to] (counted without it).
  void _dropped(int from, int to) {
    final entries = _entries;
    final l = entries.removeAt(from);
    if (l == null) return;
    final heading = entries.lastIndexOf(null);
    if (to <= heading) {
      _place(l, own: true, at: math.max(0, to - 1));
    } else {
      _place(l, own: false, at: to - heading - 1);
    }
  }

  /// Share may still be locked while Annotate is open, and so may Import.
  Future<void> _share(AnnotationLayer l) async {
    final ink = _ink;
    if (await askPasscode(context, LockedTool.share)) await shareLayer(ink, l);
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final id = _ink.id;
    final library = Library.shared;
    if (!await askPasscode(context, LockedTool.import)) return;
    try {
      final json = await pickLayerFile(l10n.layersFileType);
      if (json == null || !mounted) return;
      // Its id may be another score's in another library.
      if (!identical(library, Library.shared)) return;
      // Sync may have brought other ink meanwhile: on with that.
      final ink = ScoreInk.of(id);
      // Saved, user-renamable name: the fallback stays in English.
      final layer = AnnotationLayer(json['name'] as String? ?? 'Imported');
      ink
        ..importLayer(json, layer.id)
        ..addOwnLayer(layer)
        ..saveLayers();
      _note = l10n.layersImported(layer.name);
      _change(() {});
    } on Object {
      if (mounted) setState(() => _note = l10n.layersImportInvalid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Gives a score with no layers at all one, before the list is read.
    final active = _ink.activeLayer;
    final entries = _entries;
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
                child: Text(l10n.layersTitle, style: EncoreText.label()),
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
          ConstrainedBox(
            // Scrolls itself when long, so a drag near its ends scrolls on.
            constraints: BoxConstraints(
              maxHeight: math.max(220, MediaQuery.sizeOf(context).height - 240),
            ),
            child: ReorderableListView(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              padding: EdgeInsets.zero,
              proxyDecorator: (child, _, _) => Material(
                color: EncoreColors.fillRaised,
                borderRadius: BorderRadius.circular(10),
                child: child,
              ),
              onReorderItem: _dropped,
              children: [
                for (final (i, l) in entries.indexed)
                  if (l != null)
                    _row(i, l, active: l == active)
                  else
                    _heading(own: i == 0),
              ],
            ),
          ),
          if (_note case final n?)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                n,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.amber,
                ),
              ),
            ),
          const SizedBox(height: 6),
          SoftButton(
            icon: TablerIcons.file_import,
            label: l10n.layersImport,
            height: 38,
            radius: 10,
            fontSize: 13,
            onTap: _import,
          ),
        ],
      ),
    );
  }

  Widget _heading({required bool own}) {
    final l10n = context.l10n;
    return LayerGroupHeading(
      key: ValueKey(own ? #thisScore : #everyScore),
      label: own ? l10n.layersThisScore : l10n.layersEveryScore,
      addTooltip: own ? l10n.layersAddThisScore : l10n.layersAddEveryScore,
      onAdd: () => _add(own: own),
      empty: own
          ? (_ink.ownLayers.isEmpty ? l10n.layersNoneThisScore : null)
          : (SharedLayers.all.isEmpty ? l10n.layersNoneEveryScore : null),
    );
  }

  Widget _row(int i, AnnotationLayer l, {required bool active}) => LayerRow(
    key: ObjectKey(l),
    layer: l,
    index: i,
    active: active,
    grip: _grips.putIfAbsent(l, FocusNode.new),
    onEye: () => _toggle(l),
    onPick: () => _change(() => SharedLayers.chosen = l.id),
    onMore: () => setState(() => _menu = _menu == l ? null : l),
    onStep: (by) => _step(l, by),
    nameField: _renaming == l ? _nameField() : null,
    menu: _menu == l ? _menuRow(l) : null,
  );

  Widget _nameField() => TextField(
    autofocus: true,
    controller: _rename,
    style: EncoreText.sans(size: TextSize.callout),
    decoration: InputDecoration(
      isDense: true,
      hintText: context.l10n.layersName,
    ),
    onSubmitted: (_) => _commitRename(),
    onTapOutside: (_) => _commitRename(),
  );

  Widget _menuRow(AnnotationLayer l) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 34, top: 2, bottom: 6),
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final what in _LayerAction.values)
          SoftButton(
            label: what.label(context.l10n, own: _ink.owns(l)),
            height: 30,
            radius: 8,
            fontSize: 12,
            horizontal: 10,
            // A score keeps at least one layer.
            onTap: what == _LayerAction.delete && _ink.layers.length < 2
                ? null
                : () => _act(what, l),
          ),
      ],
    ),
  );
}

/// The ⋯ menu of a layer.
enum _LayerAction {
  move,
  rename,
  duplicate,
  share,
  delete;

  String label(AppLocalizations l10n, {required bool own}) => switch (this) {
    move => own ? l10n.layersUseEveryScore : l10n.layersUseThisScore,
    rename => l10n.commonRename,
    duplicate => l10n.commonDuplicate,
    share => l10n.commonShare,
    delete => l10n.commonDelete,
  };
}
