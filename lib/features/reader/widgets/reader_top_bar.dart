import 'dart:ui' as ui;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'reader_title_block.dart';

/// Reader toolbar: scores and setlists (each with search and create) at the
/// left, the centered title (with the setlist eyebrow and ‹ › in a setlist),
/// and annotate, bookmarks, audio and tools at the right.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    required this.score,
    required this.setlist,
    required this.openPop,
    required this.onPop,
    required this.onAnnotate,
    super.key,
  });

  final Score score;

  /// The setlist the score was opened from, if any (see [ReaderTitleBlock]).
  final Setlist? setlist;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;
  final VoidCallback onAnnotate;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.9),
            border: Border(bottom: BorderSide(color: EncoreColors.white(0.1))),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 30,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    // Equal sides keep the title centered. 2:3:2 shares the
                    // width so the right side still fits its four buttons on
                    // a portrait tablet and in narrow desktop windows.
                    Expanded(
                      flex: 2,
                      // Scores and Setlists are places, so they get names;
                      // on narrow windows they drop back to icons.
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final labels =
                              box.maxWidth >= _labeledWidth(context);
                          return Row(
                            spacing: labels ? 8 : 4,
                            children: [
                              _ToolButton(
                                icon: TablerIcons.music,
                                size: 15,
                                tooltip: 'Scores',
                                label: labels ? 'Scores' : null,
                                active: openPop == ReaderPop.scores,
                                onTap: () => onPop(ReaderPop.scores),
                              ),
                              _ToolButton(
                                icon: TablerIcons.playlist,
                                tooltip: 'Setlists',
                                label: labels ? 'Setlists' : null,
                                active: openPop == ReaderPop.setlists,
                                onTap: () => onPop(ReaderPop.setlists),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    // Fills its share (so the sides stay at the edges) and
                    // centers the title within it.
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: ReaderTitleBlock(
                            score: score,
                            setlist: setlist,
                            openPop: openPop,
                            onPop: onPop,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 4,
                        children: [
                          _ToolButton(
                            icon: TablerIcons.brush,
                            tooltip: 'Annotate',
                            onTap: onAnnotate,
                          ),
                          _ToolButton(
                            icon: TablerIcons.bookmark,
                            tooltip: 'Bookmarks',
                            active: openPop == ReaderPop.bookmarks,
                            onTap: () => onPop(ReaderPop.bookmarks),
                          ),
                          _ToolButton(
                            icon: TablerIcons.metronome,
                            tooltip: 'Practice tools',
                            active: openPop == ReaderPop.practice,
                            onTap: () => onPop(ReaderPop.practice),
                          ),
                          _ToolButton(
                            icon: TablerIcons.dots,
                            tooltip: 'More',
                            size: 17,
                            active: openPop == ReaderPop.tools,
                            onTap: () => onPop(ReaderPop.tools),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle get _labelStyle => EncoreText.sans(
  size: 13,
  weight: FontWeight.w500,
  color: EncoreColors.white(0.9),
);

/// Width the left side needs to show "Scores" and "Setlists" as words, at
/// the device's text size.
double _labeledWidth(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  double pill(String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return 12 + 16 + 7 + width + 12;
  }

  return pill('Scores') + 8 + pill('Setlists');
}

/// A toolbar button: an icon, or an icon and a [label] on a soft pill.
/// [tooltip] names it on hover and long-press.
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.active = false,
    this.size = 16,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glyph = AppIcon(icon, size: size, color: EncoreColors.white(0.85));
    final text = label;
    final button = text == null
        ? SizedBox.square(
            dimension: 40,
            child: Tap(
              onTap: onTap,
              radius: 8,
              color: active ? EncoreColors.white(0.1) : Colors.transparent,
              child: Center(child: glyph),
            ),
          )
        : _LabeledButton(
            icon: icon,
            size: size,
            label: text,
            active: active,
            onTap: onTap,
          );
    // A labeled button already says what it is.
    return text == null ? Tooltip(message: tooltip, child: button) : button;
  }
}

/// Scores or Setlists as a pill. While its popover is open it turns amber,
/// with a notch on the bar's bottom edge pointing down into the popover.
class _LabeledButton extends StatelessWidget {
  const _LabeledButton({
    required this.icon,
    required this.size,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? EncoreColors.amber : EncoreColors.white(0.9);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: 36,
          child: Tap(
            onTap: onTap,
            radius: 8,
            color: active
                ? EncoreColors.amber.withValues(alpha: 0.15)
                : EncoreColors.white(0.08),
            border: Border.all(
              color: active
                  ? EncoreColors.amber.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  AppIcon(icon, size: size, color: fg),
                  Text(label, style: _labelStyle.copyWith(color: fg)),
                ],
              ),
            ),
          ),
        ),
        if (active)
          const Positioned(
            left: 0,
            right: 0,
            // The pill sits 10 above the bar's bottom edge.
            bottom: -10,
            child: Center(
              child: CustomPaint(size: Size(12, 6), painter: _Notch()),
            ),
          ),
      ],
    );
  }
}

/// A small amber triangle pointing down.
class _Notch extends CustomPainter {
  const _Notch();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = EncoreColors.amber);
  }

  @override
  bool shouldRepaint(_Notch oldDelegate) => false;
}
