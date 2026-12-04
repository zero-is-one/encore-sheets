import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../ink/ink_model.dart';
import 'custom_stamps.dart';
import 'stamp_image_prep.dart';
import 'styled_text.dart';

/// What the stamp maker makes a stamp from.
enum MakerMode { text, draw, picture }

/// How wide the drawing area is on the page, in design points (a page is
/// 800 wide): what's drawn across the whole area is this wide when placed.
const drawPadWidth = 200.0;

/// Line width of drawn stamps, in design points.
const drawLineWidth = 3.0;

/// A stamp being made in the stamp maker: typed text with its font,
/// frame and size, strokes drawn on the drawing area, or a picture.
class StampDraft extends ChangeNotifier {
  StampDraft({this.text = ''});

  MakerMode mode = MakerMode.text;
  String text;
  StampFont font = StampFont.serif;
  TextFrame frame = TextFrame.none;

  /// Font size of the text stamp, in design points.
  double textSize = 32;

  /// Strokes drawn on the drawing area, in its pixels, and its size.
  final List<List<Offset>> strokes = [];
  Size pad = const Size(280, 160);

  /// The picture as chosen, and as it will be saved.
  Uint8List? source;
  PreparedImage? picture;
  bool inkOnly = true;
  bool preparing = false;

  /// The name typed; empty gives a default (see [save]).
  String name = '';

  void set(VoidCallback change) {
    change();
    notifyListeners();
  }

  StyledText get styled => StyledText(text.trim(), font: font, frame: frame);

  bool get canSave => switch (mode) {
    MakerMode.text => text.trim().isNotEmpty,
    MakerMode.draw => strokes.any((s) => s.isNotEmpty),
    MakerMode.picture => picture != null && !preparing,
  };

  /// The strokes as ink, in fractions of a Letter-shaped page (800 ×
  /// 1035), the frame saved stamps are kept in (`InkItem.bounds`).
  List<InkItem> get drawnInk {
    final k = drawPadWidth / pad.width;
    return [
      for (final s in strokes)
        if (s.isNotEmpty)
          InkItem(
            kind: InkKind.pen,
            layer: 0,
            color: const Color(0xFF000000),
            width: drawLineWidth,
            points: [
              for (final p in s) Offset(p.dx * k / 800, p.dy * k / 1035),
            ],
          ),
    ];
  }

  /// Saves the stamp to [stamps]. With no name typed it's called by its
  /// text, or [drawingName] / [pictureName].
  CustomStamp save(
    CustomStamps stamps, {
    required String drawingName,
    required String pictureName,
  }) {
    final typed = name.trim();
    switch (mode) {
      case MakerMode.text:
        return stamps.add(typed.isEmpty ? text.trim() : typed, [
          InkItem(
            kind: InkKind.stamp,
            layer: 0,
            color: const Color(0xFF000000),
            width: textSize,
            points: const [Offset.zero],
            text: styled.id,
          ),
        ]);
      case MakerMode.draw:
        return stamps.add(typed.isEmpty ? drawingName : typed, drawnInk);
      case MakerMode.picture:
        final p = picture!;
        return stamps.addImage(
          typed.isEmpty ? pictureName : typed,
          p.png,
          p.aspect,
          tint: inkOnly,
        );
    }
  }
}

/// The stamp maker's draft while it's open in the stamps panel; null when
/// the panel shows the palette.
final stampMaker = ValueNotifier<StampDraft?>(null);
