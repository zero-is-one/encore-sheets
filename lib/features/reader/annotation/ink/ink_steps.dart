part of 'ink_model.dart';

/// Where an undo or redo changed the ink: the 0-based page, and the box (in
/// page fractions) around what came, went or changed there.
typedef InkChange = ({int page, Rect? spot});

/// An undo step that isn't about the ink (printed music pasted): where it
/// shows, and what undoes it and does it again. They return false when what
/// it changed is gone since (sync brought other marks).
typedef OtherStep = ({
  int page,
  Rect spot,
  bool Function() undo,
  bool Function() redo,
});

class _Edit {
  _Edit(
    this.page,
    this.before,
    this.after, {
    Object? step,
    this.other,
    this.also,
  }) : step = step ?? Object();

  /// The page ink went to in the same step, dragged there from [page].
  final _Edit? also;

  /// What it did to each page.
  List<_Edit> get parts => [this, ?also];

  /// Set for a step that isn't about the ink; [before] and [after] are
  /// empty then.
  final OtherStep? other;

  /// The same for this step however it's rewritten (joined, relabelled).
  final Object step;

  final int page;
  final List<InkItem> before;
  final List<InkItem> after;
}
