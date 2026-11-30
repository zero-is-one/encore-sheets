import 'dart:ui' as ui;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// Reader toolbar: scores and setlists (each with search and create), then
/// the title/setlist left-aligned; annotate, bookmarks, audio and tools at
/// the right.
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

  /// The setlist the score was opened from; without one the subtitle shows
  /// the page count instead of the setlist position.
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
                    _ToolButton(
                      icon: FontAwesomeIcons.music,
                      size: 15,
                      active: openPop == ReaderPop.scores,
                      onTap: () => onPop(ReaderPop.scores),
                    ),
                    const SizedBox(width: 4),
                    _ToolButton(
                      icon: FontAwesomeIcons.listOl,
                      active: openPop == ReaderPop.setlists,
                      onTap: () => onPop(ReaderPop.setlists),
                    ),
                    Container(
                      width: 1,
                      height: 24,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: EncoreColors.white(0.12),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Tap(
                          // The title opens the setlist, when there is one.
                          onTap: setlist == null
                              ? null
                              : () => onPop(ReaderPop.setlist),
                          radius: 8,
                          color: openPop == ReaderPop.setlist
                              ? EncoreColors.white(0.06)
                              : Colors.transparent,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  score.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EncoreText.serif(
                                    size: 18,
                                    weight: FontWeight.w500,
                                    height: 22 / 18,
                                  ),
                                ),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: '${score.composer} · '),
                                      if (setlist case final l?) ...[
                                        TextSpan(
                                          text: l.name,
                                          style: const TextStyle(
                                            color: EncoreColors.amber,
                                          ),
                                        ),
                                        TextSpan(
                                          text:
                                              ' · ${setlistIndex(l, score) + 1} of ${l.scoreIds.length}',
                                        ),
                                      ] else
                                        TextSpan(text: '${score.pages} pages'),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EncoreText.sans(
                                    size: 11.5,
                                    height: 16 / 11.5,
                                    color: EncoreColors.white(0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Row(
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
