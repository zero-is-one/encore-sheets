import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/marks/cover_markings.dart';

/// Asks which score fills a placeholder ([note] is its reminder, e.g.
/// "Hymn TBC"). Returns the chosen score id, or null if dismissed.
Future<int?> pickPlaceholderScore(BuildContext context, {String note = ''}) =>
    showDialog<int>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380, maxHeight: 460),
          child: FrostedPanel(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Text(
                    note.isEmpty
                        ? context.l10n.setlistChooseScore
                        : context.l10n.setlistChooseFor(note),
                    style: EncoreText.serif(size: 17),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final s in Library.shared.visibleScores)
                        Tap(
                          onTap: () => Navigator.of(context).pop(s.id),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 26,
                                  child: MarkedScoreCover(score: s),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    s.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: EncoreText.sans(size: 13.5),
                                  ),
                                ),
                                Text(
                                  s.composerSurname,
                                  style: EncoreText.sans(
                                    size: 12,
                                    color: EncoreColors.white(0.45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
