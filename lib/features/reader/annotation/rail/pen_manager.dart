import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'pen_editor.dart';
import 'pen_manager_list.dart';

/// The pen manager, centered over the reader (the pen strip's Edit pens):
/// every saved pen on the left, to pick, drag into order or add to, and
/// the [PenEditor] of the one in hand on the right. In a narrow window
/// the pens are a row of chips above the editor. Escape, the ×, Done or a
/// tap outside closes it.
class PenManager extends StatelessWidget {
  const PenManager({required this.session, super.key});

  final AnnotationSession session;

  /// Below this width the pens list turns into a row of chips.
  static const _wide = 560.0;

  /// Restore: the starting pens replace the saved ones, with Undo.
  void _restore(BuildContext context) {
    final (old, hand) = session.restoreStartingPens();
    showUndoToast(
      context,
      context.l10n.penStartingRestored,
      () => session.replacePens(old, hand),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final screen = MediaQuery.sizeOf(context);
    final width = math.min(660.0, screen.width - 24);
    final wide = width >= _wide;
    final editor = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: PenEditor(session: s),
    );
    final hairline = ColoredBox(color: EncoreColors.white(0.08));
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): s.closePenManager,
      },
      child: Focus(
        autofocus: true,
        child: FrostedPanel(
          radius: 20,
          padding: EdgeInsets.zero,
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.max(240, screen.height - 40),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.annotationToolPens,
                          style: EncoreText.serif(size: 19),
                        ),
                      ),
                      Tooltip(
                        message: l10n.commonClose,
                        child: Semantics(
                          button: true,
                          label: l10n.commonClose,
                          excludeSemantics: true,
                          child: Tap(
                            radius: 9,
                            onTap: s.closePenManager,
                            child: SizedBox.square(
                              dimension: 36,
                              child: Center(
                                child: AppIcon(
                                  TablerIcons.x,
                                  size: 18,
                                  color: EncoreColors.white(0.7),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 1, child: hairline),
                if (wide)
                  Flexible(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 210, child: PenList(session: s)),
                        // The editor is the taller side, so it carries
                        // the line between them.
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: EncoreColors.white(0.08),
                                ),
                              ),
                            ),
                            child: editor,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  PenChips(session: s),
                  SizedBox(height: 1, child: hairline),
                  Flexible(child: editor),
                ],
                SizedBox(height: 1, child: hairline),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      SoftButton(
                        icon: TablerIcons.refresh,
                        label: l10n.penRestoreStarting,
                        height: 36,
                        radius: 10,
                        fontSize: 12.5,
                        horizontal: 12,
                        onTap: () => _restore(context),
                      ),
                      const Spacer(),
                      AmberButton(
                        label: l10n.commonDone,
                        height: 36,
                        radius: 10,
                        fontSize: 12.5,
                        onTap: s.closePenManager,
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
  }
}

/// The pen manager over the reader: a dimmed backdrop that closes it when
/// tapped, and the manager in the middle.
class PenManagerLayer extends StatelessWidget {
  const PenManagerLayer({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Semantics(
          label: context.l10n.commonClose,
          button: true,
          child: GestureDetector(
            onTap: session.closePenManager,
            behavior: HitTestBehavior.opaque,
            child: const ColoredBox(color: Colors.black54),
          ),
        ),
      ),
      Center(child: PenManager(session: session)),
    ],
  );
}
