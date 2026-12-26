import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// How far through a setlist the reader is: one pill per piece (played ones
/// soft violet, the open one full violet, the rest faint), or, past
/// [maxPills] pieces where pills would be slivers, one bar filled up to and
/// including the open piece.
class SetlistProgressBar extends StatelessWidget {
  const SetlistProgressBar({
    required this.count,
    required this.index,
    super.key,
  });

  /// Pieces in the setlist, and the open one's 0-based index.
  final int count;
  final int index;

  static const maxPills = 12;
  static const _height = 4.0;

  static final _played = EncoreColors.setlist.withValues(alpha: 0.55);
  static final _ahead = EncoreColors.fillActive;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox(height: _height);
    if (count > maxPills) {
      final filled = ((index + 1) / count).clamp(0.0, 1.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(_height / 2),
        child: SizedBox(
          height: _height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: _ahead),
              FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: filled,
                child: const ColoredBox(color: EncoreColors.setlist),
              ),
            ],
          ),
        ),
      );
    }
    return Row(
      spacing: 3,
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: i < index
                    ? _played
                    : i == index
                    ? EncoreColors.setlist
                    : _ahead,
                borderRadius: BorderRadius.circular(_height / 2),
              ),
            ),
          ),
      ],
    );
  }
}
