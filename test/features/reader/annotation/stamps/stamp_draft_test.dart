import 'dart:typed_data';

import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_maker_picture.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;

void main() {
  test('the drawing scales with its area, in Undo too', () {
    final d = StampDraft()
      ..pad = const Size(400, 170)
      ..startStroke(const Offset(300, 100))
      ..extendStroke(const Offset(380, 100))
      ..startStroke(const Offset(40, 40));
    final before = d.drawnInk;
    d.pad = const Size(200, 170);
    expect(d.strokes.first.points, const [Offset(150, 50), Offset(190, 50)]);
    // The same stamp comes of it.
    for (final (n, i) in d.drawnInk.indexed) {
      expect(i.width, closeTo(before[n].width, 1e-9));
      expect(
        (i.points.first - before[n].points.first).distance,
        closeTo(0, 1e-9),
      );
    }
    d.undo();
    expect(d.strokes.single.points.last, const Offset(190, 50));
  });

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
      ..size = 40;
    expect(d.canSave, isTrue);
    final made = save(d);
    expect(made.name, 'Solo B');
    final item = made.items.single;
    expect(item.kind, InkKind.stamp);
    expect(item.text, 'text:serif,box:Solo B');
    // Set like the app's own text stamps at that size.
    expect(item.width, stampFontSize(item.text, 40));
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

  test('drawn strokes become pen ink fitted to the stamp size', () {
    final d = StampDraft()..pad = const Size(280, 160);
    expect(d.mode, MakerMode.draw);
    expect(d.canSave, isFalse);
    expect(d.drawFit, isNull);
    d
      ..startStroke(Offset.zero)
      ..extendStroke(const Offset(280, 0));
    // A long flat line: its width is what's fitted.
    final fit = d.drawFit!;
    expect(fit.box.width * fit.scale, closeTo(d.size * drawWidthFor, 1e-9));
    final made = save(d);
    expect(made.name, 'Drawing');
    expect(made.keepColours, isFalse);
    final ink = made.items.single;
    expect(ink.kind, InkKind.pen);
    expect(ink.width, closeTo(drawLineWidth * fit.scale * d.padScale, 1e-9));
    final across = (ink.points.last.dx - ink.points.first.dx) * 800;
    expect(across, closeTo(280 * fit.scale, 1e-9));

    // A tall mark is fitted by its height; a bigger size, a bigger stamp.
    final tall = StampDraft()
      ..pad = const Size(280, 160)
      ..startStroke(const Offset(100, 10))
      ..extendStroke(const Offset(100, 150));
    final small = tall.drawFit!;
    expect(
      small.box.height * small.scale,
      closeTo(tall.size * drawHeightFor, 1e-9),
    );
    tall.size = 72;
    expect(tall.drawFit!.scale, closeTo(small.scale * 2, 1e-9));
  });

  test('a drawing in colour keeps its colours when placed', () {
    final d = StampDraft()
      ..pad = const Size(280, 160)
      ..pen = HSVColor.fromColor(const Color(0xFF2563EB))
      ..penAlpha = 0.5
      ..penWidth = 6
      ..startStroke(const Offset(10, 10))
      ..extendStroke(const Offset(100, 40));
    final k = d.drawFit!.scale * d.padScale;
    final made = save(d);
    expect(made.keepColours, isTrue);
    final ink = made.items.single;
    expect(ink.color.toARGB32(), 0xFF2563EB);
    expect(ink.opacity, closeTo(0.5, 0.01));
    expect(ink.width, closeTo(6 * k, 1e-9));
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
    expect(made.items.single.width, d.pictureHeight);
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

    // The palette's size grows the user's own stamps as it does the
    // app's: twice the default, twice as big.
    StampPrefs.shared.setSize(StampPrefs.defaultSize * 2);
    final big = stampInk(mine.id, Offset.zero, const Color(0xFF000000), 0);
    expect(big.single.width, 8);
    expect(big.single.points.last.dx, closeTo(0.1, 1e-9));
    expect(big.single.points.first.dx, closeTo(-0.1, 1e-9));
    StampPrefs.shared.setSize(StampPrefs.defaultSize);

    StampPrefs.shared.fromJson(StampPrefs.shared.toJson());
    expect(StampPrefs.shared.opacity, 0.5);
    StampPrefs.shared.setOpacity(0);
    expect(StampPrefs.shared.opacity, StampPrefs.minOpacity);
  });

  test(
    'a picture still being prepared does not come back after Revert',
    () async {
      final picture = img.Image(width: 20, height: 20)
        ..clear(img.ColorRgb8(0, 0, 0));
      final d = StampDraft()
        ..mode = MakerMode.picture
        ..source = img.encodePng(picture);
      final job = prepareStampPicture(d);
      expect(d.preparing, isTrue);
      d.revert();
      expect(d.preparing, isFalse);
      await job;
      d.mode = MakerMode.picture;
      expect(d.picture, isNull);
      expect(d.canSave, isFalse);
    },
  );

  test('Undo during a press ends what it draws or rubs out', () {
    final d = StampDraft()
      ..pad = const Size(280, 160)
      ..startStroke(const Offset(10, 10))
      ..extendStroke(const Offset(20, 10))
      ..startStroke(const Offset(10, 100))
      ..undo()
      ..extendStroke(const Offset(99, 99));
    expect(d.strokes.single.points, const [Offset(10, 10), Offset(20, 10)]);
    d
      ..startErase(const Offset(15, 10))
      ..undo()
      ..eraseAt(const Offset(15, 10));
    expect(d.strokes, hasLength(1));
    // The next press draws again.
    d
      ..startStroke(const Offset(50, 50))
      ..extendStroke(const Offset(60, 50));
    expect(d.strokes.last.points, hasLength(2));
  });
}
