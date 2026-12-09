import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/score.dart';
import 'score_thumbnails.dart';

/// A score's cover in lists and details (3:4): a picture of its first page
/// ([ScoreThumbnails]), cropped from the top, with [markings] over it.
/// Until the picture is drawn, and if it can't be, it's a blank page.
class ScoreCover extends StatelessWidget {
  const ScoreCover({
    required this.score,
    this.shadow = true,
    this.markings,
    super.key,
  });

  final Score score;
  final bool shadow;

  /// Drawn over the whole first page (its ink and other markings), cropped
  /// with it. Kept out of the picture, which is drawn once and saved, so
  /// a change to the markings shows at once.
  final Widget? markings;

  static const _paper = Color(0xFFFBF8F0);

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: LayoutBuilder(
        builder: (context, box) {
          // Corner and shadow grow with the cover.
          final k = box.maxWidth / 186;
          final radius = BorderRadius.circular(6 * k);
          return DecoratedBox(
            decoration: BoxDecoration(
              color: _paper,
              borderRadius: radius,
              boxShadow: shadow
                  ? [
                      BoxShadow(
                        color: const Color(0x73000000),
                        offset: Offset(0, 9 * k),
                        blurRadius: 20 * k,
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: FutureBuilder<Uint8List?>(
                future: ScoreThumbnails.of(score),
                initialData: ScoreThumbnails.ready(score),
                builder: (context, snap) => switch (snap.data) {
                  final png? => _page(png),
                  null => const SizedBox.expand(),
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _page(Uint8List png) {
    final image = Image.memory(
      png,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
    final over = markings;
    final size = pngSize(png);
    if (over == null || size == null) return image;
    // The page at its own shape, cropped as the picture is, so the
    // markings stay on the music they mark.
    return FittedBox(
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.hardEdge,
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              png,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
            over,
          ],
        ),
      ),
    );
  }
}

/// A PNG's width and height in pixels, read from its header; null when
/// [bytes] isn't a PNG.
@visibleForTesting
Size? pngSize(Uint8List bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (bytes.length < 24) return null;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return null;
  }
  final header = ByteData.sublistView(bytes, 16, 24);
  final w = header.getUint32(0);
  final h = header.getUint32(4);
  if (w == 0 || h == 0) return null;
  return Size(w.toDouble(), h.toDouble());
}
