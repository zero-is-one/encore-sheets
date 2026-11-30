import 'dart:ui' as ui;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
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
                      child: Row(
                        spacing: 4,
                        children: [
                          _ToolButton(
                            icon: FontAwesomeIcons.music,
                            size: 15,
                            active: openPop == ReaderPop.scores,
                            onTap: () => onPop(ReaderPop.scores),
                          ),
                          _ToolButton(
                            icon: FontAwesomeIcons.listOl,
                            active: openPop == ReaderPop.setlists,
                            onTap: () => onPop(ReaderPop.setlists),
                          ),
                        ],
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
                            icon: FontAwesomeIcons.penNib,
                            onTap: onAnnotate,
                          ),
                          _ToolButton(
                            icon: FontAwesomeIcons.solidBookmark,
                            color: EncoreColors.amber,
                            active: openPop == ReaderPop.bookmarks,
                            onTap: () => onPop(ReaderPop.bookmarks),
                          ),
                          _ToolButton(
                            icon: FontAwesomeIcons.waveSquare,
                            active: openPop == ReaderPop.audio,
                            onTap: () => onPop(ReaderPop.audio),
                          ),
                          _ToolButton(
                            icon: FontAwesomeIcons.ellipsis,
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

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.color,
    this.size = 16,
  });

  final FaIconData icon;
  final VoidCallback onTap;
  final bool active;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 40,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: active ? EncoreColors.white(0.1) : Colors.transparent,
        child: Center(
          child: Fa(icon, size: size, color: color ?? EncoreColors.white(0.85)),
        ),
      ),
    );
  }
}
