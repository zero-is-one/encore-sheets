import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Page heading with subtitle, plus the "Continue setlist" strip (all view)
/// or the back link and setlist actions (other views).
class LibraryTitleRow extends StatelessWidget {
  const LibraryTitleRow({
    required this.heading,
    required this.subtitle,
    required this.showContinue,
    required this.showBack,
    required this.showSetlistActions,
    required this.onBack,
    required this.onResume,
    required this.onAddScores,
    super.key,
  });

  final String heading;
  final String subtitle;
  final bool showContinue;
  final bool showBack;
  final bool showSetlistActions;
  final VoidCallback onBack;
  final VoidCallback onResume;
  final VoidCallback onAddScores;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final sm = width >= 640;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          heading,
          style: EncoreText.serif(
            size: sm ? 40 : 34,
            height: 1,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.5)),
        ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showBack)
          SoftButton(
            icon: FontAwesomeIcons.arrowLeft,
            label: 'All scores',
            height: 36,
            radius: 18,
            fontSize: 12.5,
            horizontal: 14,
            bordered: false,
            onTap: onBack,
          ),
        if (showSetlistActions) ...[
          SoftButton(
            icon: FontAwesomeIcons.play,
            label: 'Play',
            height: 44,
            radius: 12,
            bordered: false,
            onTap: () {},
          ),
          AmberButton(
            icon: FontAwesomeIcons.plus,
            label: 'Add scores',
            height: 44,
            radius: 12,
            glow: true,
            onTap: onAddScores,
          ),
        ],
      ],
    );

    if (!showContinue) {
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 16,
        children: [title, actions],
      );
    }
    final card = ContinueSetlistCard(onResume: onResume);
    if (!sm) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, const SizedBox(height: 16), card],
      );
    }
    return Row(
      children: [
        Expanded(child: title),
        const SizedBox(width: 16),
        SizedBox(width: 420, child: card),
      ],
    );
  }
}

class ContinueSetlistCard extends StatelessWidget {
  const ContinueSetlistCard({required this.onResume, super.key});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final setlist = sampleSetlists.first;
    final current = setlist.scores[setlist.position - 1];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: EncoreColors.amber.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const _PulseDot(),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CONTINUE SETLIST',
                  style: EncoreText.label(color: EncoreColors.amber, size: 10),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        setlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.serif(size: 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 2,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${setlist.position} of ${setlist.scoreIds.length}',
                              style: EncoreText.sans(
                                size: 12,
                                weight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                            TextSpan(
                              text: ' · ${current.title} · resume at page 1',
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: 12,
                          color: EncoreColors.white(0.6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Row(
                    children: [
                      for (var i = 0; i < setlist.scoreIds.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: i < setlist.position - 1
                                  ? EncoreColors.amber
                                  : i == setlist.position - 1
                                  ? EncoreColors.amber.withValues(alpha: 0.6)
                                  : EncoreColors.white(0.1),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          AmberButton(
            icon: FontAwesomeIcons.play,
            label: 'Resume',
            height: 40,
            radius: 12,
            fontSize: 13,
            onTap: onResume,
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot();

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 8,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: 1 + _c.value,
              child: Opacity(
                opacity: 0.6 * (1 - _c.value),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: 8),
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                color: EncoreColors.amber,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: 8),
            ),
          ],
        ),
      ),
    );
  }
}
