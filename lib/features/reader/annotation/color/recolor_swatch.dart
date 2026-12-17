import 'package:material_ui/material_ui.dart';

import '../annotation_session.dart';
import 'color_popup.dart';

/// The last swatch of the colors that recolor the chosen ink: any other
/// color, from the color picker. All that is tried while the popup is open
/// is one undo step.
class RecolorSwatch extends StatefulWidget {
  const RecolorSwatch({
    required this.session,
    required this.color,
    required this.inRow,
    super.key,
  });

  final AnnotationSession session;

  /// The chosen ink's color; [inRow] when the row has a swatch for it.
  final Color? color;
  final bool inRow;

  @override
  State<RecolorSwatch> createState() => _RecolorSwatchState();
}

class _RecolorSwatchState extends State<RecolorSwatch> {
  /// The undo steps there were after this popup's, once it has made one.
  int? _step;

  void _recolor(Color c) {
    final ink = widget.session.ink;
    if (ink == null) return;
    widget.session.recolorInkSelection(
      c,
      join: _step != null && _step == ink.checkpoint(),
    );
    _step = ink.checkpoint();
  }

  @override
  Widget build(BuildContext context) => ColorPopupSwatch(
    color: widget.color,
    inRow: widget.inRow,
    onOpen: () => _step = null,
    onChanged: _recolor,
    session: widget.session,
  );
}
