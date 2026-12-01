import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/score.dart';
import 'score_thumbnails.dart';

/// A score's cover in lists and details (3:4): a picture of its first page
/// ([ScoreThumbnails]), cropped from the top. Until the picture is drawn,
/// and if it can't be, it's a blank page.
class ScoreCover extends StatelessWidget {
  const ScoreCover({required this.score, this.shadow = true, super.key});

  final Score score;
  final bool shadow;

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
                  final png? => Image.memory(
                    png,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                  null => const SizedBox.expand(),
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
