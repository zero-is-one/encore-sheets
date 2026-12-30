import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Centered card over a dimmed backdrop (display options, reader settings).
class ReaderDialog extends StatelessWidget {
  const ReaderDialog({
    this.eyebrow,
    required this.title,
    required this.width,
    required this.onClose,
    required this.children,
    this.slivers = const [],
    this.onBack,
    super.key,
  });

  /// Small caps line above [title]; none when null.
  final String? eyebrow;
  final String title;
  final double width;
  final VoidCallback onClose;
  final List<Widget> children;

  /// More below [children], scrolling with them: a list that may be long,
  /// so only its rows in view are built.
  final List<Widget> slivers;

  /// A back arrow before the title, when given (a step inside the card).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: const ColoredBox(color: EncoreColors.scrimLight),
          ),
        ),
        Center(
          child: Padding(
            // Clear of a phone's notch, which a full card would reach.
            padding: PhoneScreen.either(context)
                ? MediaQuery.paddingOf(context) + const EdgeInsets.all(16)
                : const EdgeInsets.all(16),
            child: FrostedPanel(
              width: width,
              radius: 24,
              padding: const EdgeInsets.all(20),
              child: slivers.isEmpty
                  ? SingleChildScrollView(child: _top(context))
                  // As high as what's in it, up to the window's height.
                  : CustomScrollView(
                      shrinkWrap: true,
                      slivers: [
                        SliverToBoxAdapter(child: _top(context)),
                        ...slivers,
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// The title row, then [children].
  Widget _top(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          if (onBack case final back?) ...[
            RoundIconButton(
              icon: TablerIcons.arrow_left,
              tooltip: context.l10n.commonBack,
              size: 36,
              iconSize: 14,
              background: EncoreColors.fillRaised,
              onTap: back,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow case final e?) ...[
                  Text(e, style: EncoreText.label()),
                  const SizedBox(height: 2),
                ],
                Text(title, style: EncoreText.serif(size: TextSize.headline)),
              ],
            ),
          ),
          RoundIconButton(
            icon: TablerIcons.x,
            tooltip: context.l10n.commonClose,
            size: 36,
            iconSize: 14,
            background: EncoreColors.fillRaised,
            onTap: onClose,
          ),
        ],
      ),
      ...children,
    ],
  );
}
