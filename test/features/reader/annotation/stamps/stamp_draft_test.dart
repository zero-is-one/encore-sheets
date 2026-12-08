import 'dart:typed_data';

import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final stamps = CustomStamps.shared;
  setUp(() {
    stamps.fromJson(const {});
    StampPrefs.shared.fromJson(const {});
  });

  CustomStamp save(StampDraft d) =>
      d.save(stamps, drawingName: 'Drawing', pictureName: 'Picture');

  test('styled text ids round-trip, and others are not styled text', () {
    const t = StyledText('Tpt 2: solo', font: StampFont.sans);
    expect(t.id, 'text:sans,none:Tpt 2: solo');
    final back = StyledText.parse(t.id)!;
    expect(back.text, 'Tpt 2: solo');
    expect(back.font, StampFont.sans);
    expect(back.frame, TextFrame.none);
    expect(StyledText.parse('rit.'), isNull);
    expect(StyledText.parse('box:A'), isNull);
    expect(StyledText.parse('text:sans,none:'), isNull);
    expect(StyledText.parse('text:wide,box:x'), isNull);
  });

  test('a text stamp is saved as one styled item, named by its text', () {
    final d = StampDraft(text: '  Solo B ')
      ..frame = TextFrame.box
      ..textSize = 40;
    expect(d.canSave, isTrue);
    final made = save(d);
    expect(made.name, 'Solo B');
    final item = made.items.single;
    expect(item.kind, InkKind.stamp);
    expect(item.text, 'text:serif,box:Solo B');
    expect(item.width, 40);
    // Boxed around its point, wider than tall.
    final b = item.bounds;
    expect(b.center.dx, closeTo(0, 1e-9));
    expect(b.width, greaterThan(b.height));
    expect(StampDraft().canSave, isFalse);
  });

  test('a framed text stamp is bigger than its bare text', () {
    const bare = StyledText('molto');
    const boxed = StyledText('molto', frame: TextFrame.box);
    final a = styledTextExtent(bare, 30);
    final b = styledTextExtent(boxed, 30);
    expect(b.width, greaterThan(a.width));
    expect(b.height, greaterThan(a.height));
  });

  test('drawn strokes become pen ink scaled to the page', () {
    final d = StampDraft()..pad = const Size(280, 160);
    expect(d.mode, MakerMode.draw);
    expect(d.canSave, isFalse);
    d
      ..startStroke(Offset.zero)
      ..extendStroke(const Offset(280, 0));
    final made = save(d);
    expect(made.name, 'Drawing');
    expect(made.keepColours, isFalse);
    final ink = made.items.single;
    expect(ink.kind, InkKind.pen);
    expect(ink.width, drawLineWidth);
    // Across the whole pad is drawPadWidth design points of an 800 page.
    final b = inkBounds([ink]);
    expect(b.width - ink.width * 2 / 800, closeTo(drawPadWidth / 800, 1e-9));
  });

  test('a drawing in colour keeps its colours when placed', () {
    final d = StampDraft()
      ..pad = const Size(280, 160)
      ..pen = HSVColor.fromColor(const Color(0xFF2563EB))
      ..penAlpha = 0.5
      ..penWidth = 6
      ..startStroke(const Offset(10, 10))
      ..extendStroke(const Offset(100, 40));
    final made = save(d);
    expect(made.keepColours, isTrue);
    final ink = made.items.single;
    expect(ink.color.toARGB32(), 0xFF2563EB);
    expect(ink.opacity, closeTo(0.5, 0.01));
    expect(ink.width, 6);
    // The stamp colour doesn't replace its own; the palette opacity
    // still applies.
    final placed = stampInk(made.id, Offset.zero, const Color(0xFFDC2626), 0);
    expect(placed.single.color.toARGB32(), 0xFF2563EB);
    expect(stamps.byId(made.id)?.keepColours, isTrue);
    stamps.fromJson(stamps.toJson());
    expect(stamps.byId(made.id)?.keepColours, isTrue);
  });

  test('erase, pick colour, undo, redo and revert', () {
    final d = StampDraft(text: 'Solo')..pad = const Size(280, 160);
    expect(d.mode, MakerMode.text);
    d
      ..mode = MakerMode.draw
      ..pen = HSVColor.fromColor(const Color(0xFF16A34A))
      ..startStroke(const Offset(10, 10))
      ..extendStroke(const Offset(100, 10))
      ..pen = HSVColor.fromColor(drawInk)
      ..startStroke(const Offset(10, 100))
      ..extendStroke(const Offset(100, 100));
    expect(d.strokes, hasLength(2));

    // The eyedropper takes the green line's colour, then the pen is back.
    d
      ..padTool = PadTool.picker
      ..pickAt(const Offset(50, 12));
    expect(d.penColor.toARGB32(), 0xFF16A34A);
    expect(d.padTool, PadTool.pen);

    // The eraser takes the whole line it touches; undo brings it back.
    d.startErase(const Offset(50, 100));
    expect(d.strokes, hasLength(1));
    d.undo();
    expect(d.strokes, hasLength(2));
    d.redo();
    expect(d.strokes, hasLength(1));
    d.clearDrawing();
    expect(d.strokes, isEmpty);
    d.undo();
    expect(d.strokes, hasLength(1));

    d
      ..name = 'Green'
      ..revert();
    expect(d.strokes, isEmpty);
    expect(d.canUndo, isFalse);
    expect(d.mode, MakerMode.text);
    expect(d.text, 'Solo');
    expect(d.name, isEmpty);
    expect(d.penColor.toARGB32(), drawInk.toARGB32());
  });

  test('a picture is saved with its image, and placed as one item', () {
    final d = StampDraft()
      ..mode = MakerMode.picture
      ..name = 'Logo'
      ..picture = (png: Uint8List.fromList([1, 2, 3]), aspect: 2.0);
    final made = save(d);
    expect(made.name, 'Logo');
    final id = made.items.single.text;
    expect(id, startsWith(imagePrefix));
    final img = StampImages.shared.forId(id)!;
    expect(img.aspect, 2);
    expect(img.tint, isTrue);
    // Twice as wide as high.
    final e = stampExtent(id, 30)!;
    expect(e.width, 60);
    expect(e.height, 30);

    // The picture is saved with the stamps, and stays when it's deleted.
    final json = stamps.toJson();
    stamps
      ..fromJson(json)
      ..remove(made.id);
    expect(StampImages.shared.forId(id)?.png, [1, 2, 3]);
  });

  test('placed stamps take the palette opacity', () {
    StampPrefs.shared.setOpacity(0.5);
    final glyph = stampInk(
      'smufl:coda',
      Offset.zero,
      const Color(0xFF000000),
      0,
    );
    expect(glyph.single.opacity, 0.5);
    final mine = stamps.add('Line', const [
      InkItem(
        kind: InkKind.highlighter,
        layer: 0,
        color: Color(0xFF000000),
        width: 4,
        opacity: 0.4,
        points: [Offset.zero, Offset(0.1, 0)],
      ),
    ]);
    final placed = stampInk(mine.id, Offset.zero, const Color(0xFF000000), 0);
    expect(placed.single.opacity, closeTo(0.2, 1e-9));

    StampPrefs.shared.fromJson(StampPrefs.shared.toJson());
    expect(StampPrefs.shared.opacity, 0.5);
    StampPrefs.shared.setOpacity(0);
    expect(StampPrefs.shared.opacity, StampPrefs.minOpacity);
  });
}
