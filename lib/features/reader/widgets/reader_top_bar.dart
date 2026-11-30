import 'dart:ui' as ui;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// Reader toolbar: back to Library + search, title/setlist, bookmarks,
/// audio and tools.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    required this.score,
    required this.openPop,
    required this.onBack,
    required this.onPop,
    super.key,
  });

  final Score score;
  final ReaderPop? openPop;
  final VoidCallback onBack;
  final ValueChanged<ReaderPop> onPop;

  @override
  Widget build(BuildContext context) {
    final setlist = sampleSetlists.first;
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
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            height: 40,
                            child: Tap(
                              onTap: onBack,
                              radius: 8,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: 8,
                                  right: 12,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Fa(
                                      FontAwesomeIcons.chevronLeft,
                                      size: 13,
                                      color: EncoreColors.white(0.9),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Library',
                                      style: EncoreText.sans(
                                        size: 15,
                                        weight: FontWeight.w500,
                                        color: EncoreColors.white(0.9),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _ToolButton(
                            icon: FontAwesomeIcons.magnifyingGlass,
                            active: openPop == ReaderPop.library,
                            onTap: () => onPop(ReaderPop.library),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Tap(
                        onTap: () => onPop(ReaderPop.setlist),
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
                                    const TextSpan(
                                      text: 'Spring Recital',
                                      style: TextStyle(
                                        color: EncoreColors.amber,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          ' · ${setlist.position} of ${setlist.scoreIds.length}',
                                    ),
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
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 4,
                        children: [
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
