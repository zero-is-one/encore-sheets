import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSLColor;

/// How a page's markings show on toned paper. For display only: what's
/// saved, printed and shared keeps its own colors. One constant or shared
/// instance per paper, since it keys recorded ink (see `InkPictureCache`).
class InkTone {
  const InkTone(this._text, {this.dark = false});

  final Color Function(Color c) _text;

  /// The paper is dark: ink too dark to see on it turns light, and
  /// highlighter glows. Otherwise only text changes.
  final bool dark;

  /// Text notes' colors: put through the paper's filter like the page, so
  /// notes stay readable and white fills don't glare.
  Color call(Color c) => _text(c);

  /// Opaque ink: pens, outlines and stamps. On dark paper a color that
  /// reads well there stays as it is; a darker one keeps its hue and turns
  /// as light as it was dark.
  Color mark(Color c) {
    if (!dark || _contrast(c.computeLuminance()) >= _readable) return c;
    final hsl = HSLColor.fromColor(c);
    final flipped = hsl.withLightness(
      (1 - hsl.lightness).clamp(hsl.lightness, _lightest),
    );
    final light = flipped.toColor();
    if (_contrast(light.computeLuminance()) >= _lifted) return light;
    // A deep blue or violet is still dark at that lightness.
    return _atLuminance(hsl, _lifted * (_paper + 0.05) - 0.05);
  }

  /// See-through ink: highlighter and the fill of shapes. On dark paper
  /// it keeps its hue and glows: brighter than the page, but well below the
  /// light music it lies under. The more see-through, the brighter the
  /// color can be, so a faint yellow stays as it is.
  Color highlight(Color c) {
    if (!dark) return c;
    final most = _glow / math.max(math.pow(c.a, 2.2), _glow);
    final least = math.min(most, _faintGlow);
    final own = c.computeLuminance();
    if (own >= least && own <= most) return c;
    return _atLuminance(HSLColor.fromColor(c), own < least ? least : most);
  }

  /// How see-through ink goes onto the page in [tone]: under the dark
  /// music of a light page, or under the light music of a dark one.
  static BlendMode under(InkTone? tone) =>
      tone != null && tone.dark ? BlendMode.lighten : BlendMode.multiply;

  /// For a picture in its own colors, at [opacity]: on dark paper light and
  /// dark change places and hues stay, so a drawing in dark lines shows and
  /// what's left of its white paper doesn't glare. Null elsewhere.
  ColorFilter? picture(double opacity) {
    if (!dark) return null;
    // Each channel less twice the pixel's mean, from the lightest.
    const on = _lightest / 3;
    const off = -2 * _lightest / 3;
    const light = 255 * _lightest;
    return ColorFilter.matrix([
      on, off, off, 0, light, //
      off, on, off, 0, light,
      off, off, on, 0, light,
      0, 0, 0, opacity, 0,
    ]);
  }

  /// The luminance of Night's page (`Paper.blank`).
  static const _paper = 0.0052;

  /// Contrast with the page below which ink turns light, and the least it
  /// then has.
  static const _readable = 3.0;
  static const _lifted = 4.5;

  /// The lightness black turns to: that of the music.
  static const _lightest = 0.945;

  /// The luminance of highlighter on the page: about 4:1 both with the page
  /// below it and the music on it.
  static const _glow = 0.16;

  /// The least luminance of a very see-through highlighter's color (more
  /// would wash out blues).
  static const _faintGlow = 0.35;

  static double _contrast(double luminance) =>
      (math.max(luminance, _paper) + 0.05) /
      (math.min(luminance, _paper) + 0.05);

  /// [c] made lighter or darker until it has [luminance].
  static Color _atLuminance(HSLColor c, double luminance) {
    var (low, high) = (0.0, 1.0);
    for (var n = 0; n < 12; n++) {
      final mid = (low + high) / 2;
      c.withLightness(mid).toColor().computeLuminance() < luminance
          ? low = mid
          : high = mid;
    }
    return c.withLightness(high).toColor();
  }
}
