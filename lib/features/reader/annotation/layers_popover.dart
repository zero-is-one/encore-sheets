import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'annotation_session.dart';

/// Layers of markings, under the annotation bar: each layer with an eye
/// (show or hide), a radio (the active layer, which new ink goes on) and a
/// ⋯ menu (rename, duplicate, share, delete); then Add layer and Import.
/// UI only: layers hold no ink yet.
class LayersPopover extends StatefulWidget {
  const LayersPopover({required this.onClose, super.key});

  final VoidCallback onClose;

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

  void _act(String what, AnnotationLayer l) => setState(() {
    _menu = null;
    switch (what) {
      case 'Rename':
        _renaming = l;
        _rename.text = l.name;
      case 'Duplicate':
        _layers.insert(
          _layers.indexOf(l) + 1,
          AnnotationLayer('${l.name} copy'),
        );
      case 'Share':
        _note = 'Sharing "${l.name}" isn\'t connected yet';
      case 'Delete':
        if (_layers.length > 1) {
          final active = _layers[AnnotationSession.activeLayer];
          _layers.remove(l);
          AnnotationSession.activeLayer = identical(active, l)
              ? 0
              : _layers.indexOf(active);
        }
    }
  });

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  'LAYERS',
                  style: EncoreText.label(
                    size: 11,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              ),
              const Spacer(),
              RoundIconButton(
                icon: TablerIcons.x,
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
                  label: 'Add layer',
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: () => setState(() {
                    _layers.add(AnnotationLayer('Layer ${_layers.length + 1}'));
                    AnnotationSession.activeLayer = _layers.length - 1;
                  }),
                ),
              ),
              Expanded(
                child: SoftButton(
                  icon: TablerIcons.file_import,
                  label: 'Import…',
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  onTap: () => setState(() {
                    _layers.add(AnnotationLayer("Colleague's bowings"));
                    _note = 'Imported a layer from "bowings.encorelayer"';
                  }),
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
    padding: const EdgeInsets.only(left: 34, bottom: 6),
    child: Wrap(
      spacing: 6,
      children: [
        for (final what in ['Rename', 'Duplicate', 'Share', 'Delete'])
          SoftButton(
            label: what,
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
