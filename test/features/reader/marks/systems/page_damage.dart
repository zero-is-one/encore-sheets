import 'dart:math';
import 'dart:typed_data';

import 'package:encore_sheets/features/reader/marks/systems/page_ink.dart';

/// Something that happens to paper, or to its scan.
typedef Damage = PageGrey Function(PageGrey page, Random random);

/// Each kind of damage on its own, and several at once.
final damages = <String, Damage>{
  'tilted': tilted,
  'bent': bent,
  'blurred': blurred,
  'faded': faded,
  'low resolution': lowResolution,
  'photocopied': photocopied,
  'shadow': shadow,
  'dark edges': darkEdges,
  'specks': specks,
  'worn away': wornAway,
  'stained': stained,
  'pencil marks': pencilMarks,
  'old scan': (p, r) =>
      specks(shadow(blurred(wornAway(tilted(stained(p, r), r), r), r), r), r),
  'bad photocopy': (p, r) =>
      photocopied(darkEdges(bent(pencilMarks(p, r), r), r), r),
};

PageGrey _map(PageGrey p, int Function(int x, int y, int v) f) {
  final out = Uint8List(p.luma.length);
  for (var y = 0; y < p.height; y++) {
    for (var x = 0; x < p.width; x++) {
      final i = y * p.width + x;
      out[i] = f(x, y, p.luma[i]).clamp(0, 255);
    }
  }
  return PageGrey(p.width, p.height, out);
}

/// [p] with each pixel taken from where [from] says, between pixels too;
/// white from off the page.
PageGrey _moved(PageGrey p, (double, double) Function(int x, int y) from) =>
    _map(p, (x, y, _) {
      final (fx, fy) = from(x, y);
      return fx < 0 || fy < 0 || fx >= p.width || fy >= p.height
          ? 255
          : _pixel(p, fx, fy);
    });

double _between(Random r, double a, double b) => a + r.nextDouble() * (b - a);

/// Laid crooked on the scanner: 0.6 to 1.6 degrees, about the middle.
PageGrey tilted(PageGrey p, Random r) =>
    turned(p, _between(r, 0.6, 1.6) * (r.nextBool() ? 1 : -1));

PageGrey turned(PageGrey p, double degrees) {
  final a = degrees * pi / 180;
  final (cx, cy) = (p.width / 2, p.height / 2);
  return _moved(
    p,
    (x, y) => (
      cx + (x - cx) * cos(a) + (y - cy) * sin(a),
      cy - (x - cx) * sin(a) + (y - cy) * cos(a),
    ),
  );
}

/// A book that doesn't lie flat: lines curve up or down along the page.
PageGrey bent(PageGrey p, Random r) {
  final by = _between(r, 5, 11) * (r.nextBool() ? 1 : -1);
  // Level at the middle of the page.
  return _moved(
    p,
    (x, y) =>
        (x.toDouble(), y + by * (cos((x / p.width - 0.5) * pi * 1.4) - 1)),
  );
}

PageGrey blurred(PageGrey p, Random r) {
  PageGrey once(PageGrey p) => _map(p, (x, y, _) {
    var sum = 0, n = 0;
    for (var yy = max(0, y - 1); yy <= min(p.height - 1, y + 1); yy++) {
      for (var xx = max(0, x - 1); xx <= min(p.width - 1, x + 1); xx++) {
        sum += p.luma[yy * p.width + xx];
        n++;
      }
    }
    return sum ~/ n;
  });
  return once(p);
}

/// Pale ink on yellowed, grainy paper.
PageGrey faded(PageGrey p, Random r) =>
    _map(p, (x, y, v) => (225 - (255 - v) * 0.45 + r.nextInt(17) - 8).round());

/// Scanned at half the detail.
PageGrey lowResolution(PageGrey p, Random r) => _map(p, (x, y, _) {
  final (l, t) = (x ~/ 2 * 2, y ~/ 2 * 2);
  var sum = 0, n = 0;
  for (var yy = t; yy < min(t + 2, p.height); yy++) {
    for (var xx = l; xx < min(l + 2, p.width); xx++) {
      sum += p.luma[yy * p.width + xx];
      n++;
    }
  }
  return sum ~/ n;
});

/// Only black and white left, thin lines thinner or gone in places.
PageGrey photocopied(PageGrey p, Random r) =>
    _map(p, (x, y, v) => v + r.nextInt(90) - 45 < 165 ? 0 : 255);

/// The gutter of a thick book: darker and darker towards one side.
PageGrey shadow(PageGrey p, Random r) {
  final left = r.nextBool();
  return _map(p, (x, y, v) {
    final d = (left ? x : p.width - x) / p.width;
    return (v * (0.35 + 0.65 * min(1, d * 4))).round();
  });
}

/// The scanner's lid around the paper, on two sides.
PageGrey darkEdges(PageGrey p, Random r) {
  final (side, bottom) = (r.nextInt(18) + 8, r.nextInt(25) + 10);
  return _map(
    p,
    (x, y, v) => x < side + y ~/ 200 || y > p.height - bottom ? 20 : v,
  );
}

PageGrey _dabs(
  PageGrey p,
  Random r,
  int count,
  double smallest,
  double largest,
  int Function(int v) paint,
) {
  final out = Uint8List.fromList(p.luma);
  for (var i = 0; i < count; i++) {
    final (cx, cy) = (r.nextInt(p.width), r.nextInt(p.height));
    final size = _between(r, smallest, largest);
    for (var y = (cy - size).ceil(); y <= cy + size; y++) {
      for (var x = (cx - size).ceil(); x <= cx + size; x++) {
        if (x < 0 || y < 0 || x >= p.width || y >= p.height) continue;
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > size * size) continue;
        out[y * p.width + x] = paint(out[y * p.width + x]);
      }
    }
  }
  return PageGrey(p.width, p.height, out);
}

/// Dust and spots of ink all over.
PageGrey specks(PageGrey p, Random r) => _dabs(p, r, 1500, 0.5, 1.6, (_) => 30);

/// Ink rubbed off in many small places and a few larger ones.
PageGrey wornAway(PageGrey p, Random r) =>
    _dabs(_dabs(p, r, 2500, 1, 4, (_) => 250), r, 25, 8, 18, (_) => 250);

/// Coffee.
PageGrey stained(PageGrey p, Random r) =>
    _dabs(p, r, 6, 40, 130, (v) => v * 7 ~/ 10);

/// A player's circles and lines, over the music and between the systems.
PageGrey pencilMarks(PageGrey p, Random r) {
  final out = Uint8List.fromList(p.luma);
  void dot(double x, double y) {
    for (var dy = 0; dy < 2; dy++) {
      for (var dx = 0; dx < 2; dx++) {
        final (px, py) = (x.round() + dx, y.round() + dy);
        if (px >= 0 && py >= 0 && px < p.width && py < p.height) {
          out[py * p.width + px] = min(out[py * p.width + px], 90);
        }
      }
    }
  }

  for (var i = 0; i < 14; i++) {
    final (cx, cy) = (
      _between(r, 0.1, 0.9) * p.width,
      _between(r, 0.08, 0.92) * p.height,
    );
    final (w, h) = (_between(r, 15, 60), _between(r, 10, 30));
    final slope = _between(r, -0.4, 0.4);
    if (i.isEven) {
      for (var a = 0.0; a < 2 * pi; a += 0.01) {
        dot(cx + w * cos(a), cy + h * sin(a));
      }
    } else {
      for (var x = -w; x < w; x += 0.5) {
        dot(cx + x, cy + x * slope + 3 * sin(x / 6));
      }
    }
  }
  return PageGrey(p.width, p.height, out);
}

/// A page as a camera or an uncropped scan shows it, with something around
/// it: the picture, and where a height on the page (0–1) is in it.
typedef Shot = ({PageGrey picture, double Function(double y) at});

/// Pages with their surroundings.
final shots = <String, Shot Function(PageGrey page, Random random)>{
  'on the scanner bed': onScannerBed,
  'photographed': photographed,
};

/// An uncropped scan: the page a little crooked, with the scanner's black
/// bed on every side and the edges of the book's other pages along one.
Shot onScannerBed(PageGrey p, Random r) {
  final by = _between(r, 0.05, 0.1);
  final a = _between(r, -0.8, 0.8) * pi / 180;
  final size = 1 - 2 * by;
  final edges = (p.width * by * 0.5).round();
  final (cx, cy) = (p.width / 2, p.height / 2);
  final picture = _map(p, (x, y, _) {
    final fx = cx + ((x - cx) * cos(a) + (y - cy) * sin(a)) / size;
    final fy = cy + (-(x - cx) * sin(a) + (y - cy) * cos(a)) / size;
    if (fy >= 0 && fy < p.height) {
      if (fx >= 0 && fx < p.width) return _pixel(p, fx, fy) * 240 ~/ 255;
      if (fx >= p.width && fx < p.width + edges) {
        return fx.toInt() % 4 == 0 ? 120 : 205;
      }
    }
    // The bed's rubber mat, not quite even.
    return 18 + (x ~/ 6 + y ~/ 6) % 2 * 14 + r.nextInt(8);
  });
  return (picture: picture, at: (y) => by + y * size);
}

/// A photo taken from the front: a little of the table around the page, the
/// far end slightly smaller, light from one side, some blur and grain.
Shot photographed(PageGrey p, Random r) {
  final by = _between(r, 0.02, 0.06);
  final far = _between(r, 0.93, 1);
  final a = _between(r, -1.2, 1.2) * pi / 180;
  final light = r.nextBool();
  final table = 70 + r.nextInt(100);
  final (cx, cy) = (p.width / 2, p.height / 2);
  final size = 1 - 2 * by;
  // The page's height at a height of the picture: what's farther up is
  // farther away, so more of the page fits in.
  double up(double v) => v / (far + (1 - far) * v);
  final picture = _map(p, (x, y, _) {
    final tx = cx + (x - cx) * cos(a) + (y - cy) * sin(a);
    final ty = cy - (x - cx) * sin(a) + (y - cy) * cos(a);
    final v = (ty / p.height - by) / size;
    final wide = size * (far + (1 - far) * v);
    final fx = cx + (tx - cx) / wide, fy = up(v) * p.height;
    final on = v >= 0 && v < 1 && fx >= 0 && fx < p.width;
    final v0 = on ? _pixel(p, fx, fy) * 0.9 : table + 12 * sin(y / 9 + x / 70);
    final from = (light ? x : p.width - x) / p.width;
    return (v0 * (0.6 + 0.4 * from) + r.nextInt(13) - 6).round();
  });
  return (
    picture: blurred(picture, r),
    at: (y) {
      // [up], the other way round.
      final v = y * far / (1 - (1 - far) * y);
      return by + v * size;
    },
  );
}

int _pixel(PageGrey p, double x, double y) {
  final (l, t) = (x.floor(), y.floor());
  final (dx, dy) = (x - l, y - t);
  int at(int x, int y) =>
      x >= p.width || y >= p.height ? 255 : p.luma[y * p.width + x];
  return ((at(l, t) * (1 - dx) + at(l + 1, t) * dx) * (1 - dy) +
          (at(l, t + 1) * (1 - dx) + at(l + 1, t + 1) * dx) * dy)
      .round();
}
