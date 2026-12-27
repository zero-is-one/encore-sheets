import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The Share card's look: a [title] and ×, then the [lines] with hairlines
/// between them, and its buttons ([footer]). It's held near the top, so it
/// doesn't jump as lines come and go; in a low window the lines scroll
/// between the title and the buttons.
class ShareFrame extends StatelessWidget {
  const ShareFrame({
    required this.title,
    required this.lines,
    required this.footer,
    required this.onClose,
    super.key,
  });

  final String title;
  final List<Widget> lines;
  final Widget footer;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final edge = MediaQuery.paddingOf(context);
      final low = box.maxHeight < 560;
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onClose,
              child: const ColoredBox(color: EncoreColors.scrimLight),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                math.max(edge.top + 12, low ? 0 : box.maxHeight * 0.13),
                12,
                edge.bottom + 12,
              ),
              child: FrostedPanel(
                width: 440,
                radius: 24,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    if (lines.isNotEmpty) Flexible(child: _lines()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                      child: footer,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _header(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox.square(
          dimension: 44,
          child: Tap(
            radius: 10,
            tooltip: context.l10n.commonClose,
            onTap: onClose,
            child: Center(
              child: AppIcon(
                TablerIcons.x,
                size: 16,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _lines() => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          DecoratedBox(
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : Border(top: BorderSide(color: EncoreColors.divider)),
            ),
            child: line,
          ),
      ],
    ),
  );
}
