import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/unsaved_work.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';

/// A loop kept: tap to loop it, or to stop looping it. Rename turns its
/// name into a field.
class SavedLoopRow extends StatefulWidget {
  const SavedLoopRow({required this.audio, required this.loop, super.key});

  final ScoreAudio audio;
  final SavedLoop loop;

  static const height = 48.0;

  @override
  State<SavedLoopRow> createState() => _SavedLoopRowState();
}

class _SavedLoopRowState extends State<SavedLoopRow> {
  final _name = TextEditingController();
  bool _naming = false;

  @override
  void initState() {
    super.initState();
    UnsavedWork.savers.add(_saveNow);
  }

  /// A name still being typed is kept when the app closes.
  Future<bool>? _saveNow() {
    _renamed();
    return null;
  }

  @override
  void dispose() {
    UnsavedWork.savers.remove(_saveNow);
    _name.dispose();
    super.dispose();
  }

  void _rename() => setState(() {
    final name = widget.loop.name;
    _naming = true;
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection(baseOffset: 0, extentOffset: name.length),
    );
  });

  void _renamed() {
    if (!_naming) return;
    setState(() => _naming = false);
    widget.audio.renameLoop(widget.loop, _name.text);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: SavedLoopRow.height,
    child: _naming ? Center(child: _field()) : _row(context.l10n),
  );

  Widget _field() => TextField(
    controller: _name,
    autofocus: true,
    onSubmitted: (_) => _renamed(),
    onTapOutside: (_) => _renamed(),
    style: EncoreText.sans(size: TextSize.callout),
    decoration: InputDecoration(
      isDense: true,
      filled: true,
      fillColor: EncoreColors.fill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _row(AppLocalizations l10n) {
    final l = widget.loop;
    final on = widget.audio.isLooping(l);
    final (from, to) = widget.audio.placeOf(l) ?? (l.a, l.b);
    return Row(
      children: [
        Expanded(
          child: Tap(
            onTap: () => widget.audio.useLoop(l),
            radius: 8,
            selected: on,
            color: on
                ? EncoreColors.amber.withValues(alpha: 0.12)
                : Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  AppIcon(
                    TablerIcons.repeat,
                    size: 15,
                    color: on ? EncoreColors.amber : EncoreColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(size: TextSize.callout),
                        ),
                        Text(
                          l10n.audioLoopRange(
                            formatDuration(from),
                            formatDuration(to),
                          ),
                          style: EncoreText.sans(
                            size: TextSize.caption,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (audioEditable) ...[
          Tap(
            onTap: _rename,
            radius: 8,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text(
                l10n.commonRename,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
          ),
          RoundIconButton(
            icon: TablerIcons.x,
            tooltip: l10n.audioDelete(l.name),
            size: 32,
            iconSize: 13,
            background: Colors.transparent,
            foreground: EncoreColors.textTertiary,
            onTap: () => widget.audio.removeLoop(l),
          ),
        ],
      ],
    );
  }
}
