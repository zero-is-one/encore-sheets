import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The seek bar with the round [play] button after it and, after a jump,
/// the [back] pill before it.
///
/// The bar and the play button are centered. The pill takes the free space
/// beside them, so on a wide screen the bar stays put when it comes and
/// goes. With too little space the bar moves over, then gets shorter.
class SeekControlsRow extends StatelessWidget {
  const SeekControlsRow({
    required this.seek,
    required this.play,
    this.back,
    super.key,
  });

  final Widget seek;
  final Widget play;
  final Widget? back;

  static const height = 48.0;

  /// The seek bar's widest.
  static const maxSeek = 768.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: CustomMultiChildLayout(
      delegate: _RowLayout(Directionality.of(context)),
      // Each is keyed by its slot: the bar keeps its state (a drag in
      // progress) when the pill comes or goes.
      children: [
        if (back case final back?) LayoutId(id: _Slot.back, child: back),
        LayoutId(id: _Slot.seek, child: seek),
        LayoutId(id: _Slot.play, child: play),
      ],
    ),
  );
}

enum _Slot { back, seek, play }

class _RowLayout extends MultiChildLayoutDelegate {
  _RowLayout(this.direction);

  final TextDirection direction;

  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final height = size.height;
    final play = layoutChild(_Slot.play, BoxConstraints.loose(size)).width;
    var back = 0.0;
    if (hasChild(_Slot.back)) {
      // A long title shortens rather than squeeze the bar.
      final most = (size.width * 0.28).clamp(0.0, 220.0);
      back =
          _gap +
          layoutChild(
            _Slot.back,
            BoxConstraints(maxWidth: most, maxHeight: height),
          ).width;
    }
    final seek = math.max(
      0.0,
      math.min(SeekControlsRow.maxSeek, size.width - back - _gap - play),
    );
    layoutChild(_Slot.seek, BoxConstraints.tight(Size(seek, height)));

    final start = math.max(back, (size.width - seek - _gap - play) / 2);
    void place(_Slot slot, double from, double width) => positionChild(
      slot,
      Offset(
        direction == TextDirection.ltr ? from : size.width - from - width,
        0,
      ),
    );
    if (back > 0) place(_Slot.back, start - back, back - _gap);
    place(_Slot.seek, start, seek);
    place(_Slot.play, start + seek + _gap, play);
  }

  @override
  bool shouldRelayout(_RowLayout old) => old.direction != direction;
}
