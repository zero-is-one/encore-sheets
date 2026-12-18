import 'dart:ui' as ui;

import 'package:encore_sheets/core/theme/ink_colors.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_hover.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_live_stroke.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_picture_cache.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_tone.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(80, 80);
final _night = Paper.night.inkTone!;

/// Contrast of [c] with the Night page.
double _contrast(Color c) =>
    (c.computeLuminance() + 0.05) /
    (Paper.night.blank.computeLuminance() + 0.05);

/// A thick line across the middle of the page.
InkItem _line(Color color, {InkKind kind = InkKind.pen, double opacity = 1}) =>
    InkItem(
      kind: kind,
      layer: 0,
      color: color,
      width: 200,
      opacity: opacity,
      points: const [Offset(0.2, 0.5), Offset(0.5, 0.5), Offset(0.8, 0.5)],
    );

/// The middle pixel of [paper] with [draw] on it, over a note there when
/// [note] is on.
Future<Color> _middle(
  Paper paper,
  void Function(Canvas canvas) draw, {
  bool note = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & _size, Paint()..color = paper.blank);
  if (note) {
    canvas.drawRect(
      Offset.zero & _size,
      Paint()..color = paper.inkTone?.call(Colors.black) ?? Colors.black,
    );
  }
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(80, 80);
  final bytes = (await image.toByteData())!;
  const at = (40 * 80 + 40) * 4;
  picture.dispose();
  image.dispose();
  return Color.fromARGB(
    255,
    bytes.getUint8(at),
    bytes.getUint8(at + 1),
    bytes.getUint8(at + 2),
  );
}

void _paintSaved(Canvas canvas, Paper paper, List<InkItem> items) =>
    InkPainter(items: items, tone: paper.inkTone).paint(canvas, _size);

Matcher _near(Color c) => predicate<Color>(
  (o) =>
      (o.r - c.r).abs() < 0.012 &&
      (o.g - c.g).abs() < 0.012 &&
      (o.b - c.b).abs() < 0.012,
  'about $c',
);

void main() {
  test('on Night, ink that reads well keeps its color', () {
    for (final c in [
      InkColors.gray,
      InkColors.red,
      InkColors.blue,
      InkColors.teal,
      InkColors.yellow,
      InkColors.pink,
      InkColors.green,
      InkColors.violet,
      InkColors.orange,
      Colors.white,
    ]) {
      expect(_night.mark(c), c);
    }
  });

  test('on Night, dark ink turns light in its own hue', () {
    expect(_contrast(_night.mark(InkColors.black)), greaterThan(12));
    for (final c in const [
      Color(0xFF1E3A8A),
      Color(0xFF0000FF),
      Color(0xFF14532D),
      Color(0xFF7F1D1D),
    ]) {
      final shown = _night.mark(c);
      expect(_contrast(shown), greaterThan(4.4), reason: '$c');
      expect(
        HSLColor.fromColor(shown).hue,
        closeTo(HSLColor.fromColor(c).hue, 2),
      );
    }
    expect(_night.mark(const Color(0x66000000)).a, closeTo(0.4, 0.001));
  });

  test('on Sepia, only text changes', () {
    final sepia = Paper.sepia.inkTone!;
    expect(sepia.mark(InkColors.black), InkColors.black);
    expect(sepia.highlight(InkColors.yellow), InkColors.yellow);
    expect(sepia.picture(1), isNull);
    expect(InkTone.under(sepia), BlendMode.multiply);
    expect(InkTone.under(null), BlendMode.multiply);
  });

  test('highlighter glows on Night, under the music', () async {
    final marker = _line(InkColors.yellow, kind: InkKind.highlighter);
    // One on its own, and two that share a layer.
    for (final items in [
      [marker],
      [marker, marker],
    ]) {
      void draw(Canvas c) => _paintSaved(c, Paper.night, items);
      final page = await _middle(Paper.night, draw);
      // The page shows through where it is the lighter (its blue).
      final glow = _night.highlight(InkColors.yellow);
      expect(page, _near(glow.withValues(blue: Paper.night.blank.b)));
      expect(_contrast(page), greaterThan(3));
      expect(
        await _middle(Paper.night, draw, note: true),
        _near(_night(Colors.black)),
      );
    }
    // White is as it was.
    expect(
      await _middle(Paper.white, (c) => _paintSaved(c, Paper.white, [marker])),
      _near(InkColors.yellow),
    );
  });

  test('a faint highlighter shows on Night too', () async {
    for (final c in [InkColors.yellow, InkColors.blue, InkColors.black]) {
      final marker = _line(c, kind: InkKind.highlighter, opacity: 0.4);
      final page = await _middle(
        Paper.night,
        (canvas) => _paintSaved(canvas, Paper.night, [marker]),
      );
      expect(_contrast(page), greaterThan(1.8), reason: '$c');
    }
  });

  test('a fill glows on Night', () async {
    const fill = Color(0xFF2563EB);
    const box = InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0x00000000),
      width: 2,
      points: [
        Offset(0.1, 0.1),
        Offset(0.9, 0.1),
        Offset(0.9, 0.9),
        Offset(0.1, 0.9),
        Offset(0.1, 0.1),
      ],
      style: InkStyle(straight: true, fill: fill),
    );
    expect(
      await _middle(Paper.night, (c) => _paintSaved(c, Paper.night, [box])),
      _near(_night.highlight(fill)),
    );
  });

  for (final paper in Paper.values) {
    for (final (kind, color) in [
      (InkKind.pen, InkColors.black),
      (InkKind.highlighter, InkColors.yellow),
    ]) {
      test('${kind.name} on ${paper.name}: the hover dot, the stroke being '
          'drawn and the saved one match', () async {
        final item = _line(color, kind: kind, opacity: 0.6);
        final saved = await _middle(
          paper,
          (c) => _paintSaved(c, paper, [item]),
        );
        final live = await _middle(
          paper,
          (c) => LiveStroke(item.copyWith(points: const []), 0).paint(
            c,
            _size,
            item.points,
            const [],
            const [],
            0,
            tone: paper.inkTone,
          ),
        );
        final hover = await _middle(
          paper,
          (c) => PenMark(
            const Offset(0.5, 0.5),
            1,
            color: color.withValues(alpha: 0.6),
            width: 200,
            flat: kind == InkKind.highlighter,
            tone: paper.inkTone,
          ).paint(c, _size),
        );
        expect(live, _near(saved));
        expect(hover, _near(saved));
      });
    }
  }

  test(
    'a picture in its own colors: dark lines turn light, red stays red',
    () async {
      Future<Color> shown(Color c) => _middle(
        Paper.night,
        (canvas) => canvas.drawRect(
          Offset.zero & _size,
          Paint()
            ..color = c
            ..colorFilter = _night.picture(1),
        ),
      );
      expect(_contrast(await shown(Colors.black)), greaterThan(12));
      expect((await shown(Colors.white)).computeLuminance(), lessThan(0.01));
      final red = await shown(const Color(0xFFCC0000));
      expect(HSLColor.fromColor(red).hue, closeTo(0, 2));
    },
  );

  test('recorded ink is drawn again only when the paper changes', () {
    final cache = InkPictureCache();
    addTearDown(cache.dispose);
    final items = [_line(InkColors.black)];
    var recorded = 0;
    void paint(Paper paper) => cache.pictureOf(
      items: items,
      selected: const {},
      size: _size,
      amount: 0,
      tone: paper.inkTone,
      outlined: false,
      record: (_) => recorded++,
    );
    paint(Paper.white);
    paint(Paper.night);
    paint(Paper.night);
    expect(recorded, 2);
    paint(Paper.sepia);
    paint(Paper.white);
    expect(recorded, 4);
  });
}
