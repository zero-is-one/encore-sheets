import 'dart:ui' as ui;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import 'practice_button.dart';
import 'reader_title_block.dart';

/// Reader toolbar: scores and setlists (each with search and create) at the
/// left, the centered title (with the setlist eyebrow and ‹ › in a setlist),
/// and annotate, bookmarks, practice (see [PracticeButton]) and tools at the
/// right.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    required this.score,
    required this.setlist,
    required this.openPop,
    required this.onPop,
    required this.onAnnotate,
    required this.metronome,
    this.tools,
    super.key,
  });

  final Score score;

  /// Drives the Practice button's tempo chip while it runs.
  final Metronome metronome;

  /// All practice tools, so the Practice button can show a playing track.
  final PracticeTools? tools;

  /// The setlist the score was opened from, if any (see [ReaderTitleBlock]).
  final Setlist? setlist;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;
  final VoidCallback onAnnotate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                          final labels = box.maxWidth >= _labeledWidth(context);
                          return Row(
                            spacing: labels ? 8 : 4,
                            children: [
                              _ToolButton(
                                icon: TablerIcons.music,
                                size: 15,
                                tooltip: l10n.toolbarScores,
                                label: labels ? l10n.toolbarScores : null,
                                active: openPop == ReaderPop.scores,
                                onTap: () => onPop(ReaderPop.scores),
                              ),
                              _ToolButton(
                                icon: TablerIcons.playlist,
                                tooltip: l10n.toolbarSetlists,
                                label: labels ? l10n.toolbarSetlists : null,
                                active: openPop == ReaderPop.setlists,
                                onTap: () => onPop(ReaderPop.setlists),
                              ),
                              // An action, not a place: icon only.
                              _ToolButton(
                                icon: TablerIcons.file_import,
                                tooltip: l10n.browseImport,
                                active: openPop == ReaderPop.import,
                                onTap: () => onPop(ReaderPop.import),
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
                            tooltip: l10n.toolsAnnotate,
                            onTap: onAnnotate,
                          ),
                          _ToolButton(
                            icon: TablerIcons.bookmark,
                            tooltip: l10n.toolbarBookmarks,
                            active: openPop == ReaderPop.bookmarks,
                            onTap: () => onPop(ReaderPop.bookmarks),
                          ),
                          PracticeButton(
                            metronome: metronome,
                            tools: tools,
                            active: openPop == ReaderPop.practice,
                            onTap: () => onPop(ReaderPop.practice),
                          ),
                          _ToolButton(
                            icon: TablerIcons.dots,
                            tooltip: l10n.commonMore,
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

/// Width the left side needs to show "Scores" and "Setlists" as words (and
/// the Import icon after them), at the device's text size.
double _labeledWidth(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  double pill(String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _labelStyle),
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    // Padding, icon, gap, text, padding, and the 1px border each side.
    return 12 + 16 + 7 + width + 12 + 2;
  }

  final l10n = context.l10n;
  // 8px of slack for glyph advances wider than their nominal size.
  return pill(l10n.toolbarScores) + 8 + pill(l10n.toolbarSetlists) + 8 + 40 + 8;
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

/// Scores or Setlists as a pill. While its popover is open it turns amber.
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
    return SizedBox(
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
    );
  }
}
