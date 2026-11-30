import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The open piece's row in the setlist dropdown, expanded into an amber
/// card: its number, title, details and tags, with an info button at the
/// right that opens the score details ([onInfo]).
class SetlistCurrentCard extends StatelessWidget {
  const SetlistCurrentCard({
    required this.score,
    required this.number,
    required this.onInfo,
    super.key,
  });

  final Score score;

  /// 1-based position in the setlist.
  final int number;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final s = score;
    const amber = EncoreColors.amber;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 6, 10),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '$number',
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: 11,
                  weight: FontWeight.w600,
                  color: amber,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.serif(size: 16, height: 1.15),
                ),
                const SizedBox(height: 2),
                Text(
                  '${s.composer} · ${s.pages} pages · ~${s.minutes} min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final t in [s.era, ...s.tags])
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: amber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          t,
                          style: EncoreText.sans(
                            size: 10.5,
                            color: EncoreColors.white(0.8),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          InfoButton(onTap: onInfo),
        ],
      ),
    );
  }
}

/// Round "i" button that opens the score details.
class InfoButton extends StatelessWidget {
  const InfoButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 32,
      child: Tap(
        onTap: onTap,
        radius: 16,
        child: const Center(
          child: Fa(
            FontAwesomeIcons.circleInfo,
            size: 15,
            color: EncoreColors.amber,
          ),
        ),
      ),
    );
  }
}
