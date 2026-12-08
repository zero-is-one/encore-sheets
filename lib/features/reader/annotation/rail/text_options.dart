import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'option_parts.dart';
import 'text_format_tools.dart';

/// The Text tool's options beside the rail, before a note is placed: the
/// same format bar a note gets while typed (see `TextFormatOverlay`),
/// setting how new text looks, its popovers opening under it, and a hint.
/// While a note is typed its bar floats above it instead.
class TextOptions extends StatelessWidget {
  const TextOptions({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: TextFormatTools(
          session: session,
          layout: (bar, popover, at) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar,
              if (popover != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                  child: popover,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: OptionHint(
                  currentTextLook(session).autoSize
                      ? l10n.annotationTextHint
                      : l10n.annotationTextBoxHint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
