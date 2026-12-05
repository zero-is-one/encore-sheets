import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import 'stamp_dock.dart';
import 'stamps.dart';

/// Whether a reader of [size] docks the stamps panel beside the page
/// (landscape tablets, desktop windows) rather than along the bottom.
bool stampDockBeside(Size size) =>
    size.width >= 840 && size.width > size.height;

/// The stamps panel is open: the Stamps tool with its options showing
/// (tap Stamps on the rail again to hide them), not folded to a strip.
bool stampDockOpen(AnnotationSession s) =>
    s.tool == AnnotationTool.stamps &&
    s.optionsOpen &&
    !StampPrefs.shared.compact;

/// Where the reader puts the stamps panel while annotating: beside the
/// page ([beside], in a row with it, so the page narrows and nothing is
/// covered) or over the bottom of the page. Each shows only in its own
/// layout (see [stampDockBeside]) and while the panel is open.
class StampDockSlot extends StatelessWidget {
  const StampDockSlot({required this.session, required this.beside, super.key});

  final AnnotationSession session;
  final bool beside;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, StampPrefs.shared]),
      builder: (context, _) {
        final media = MediaQuery.of(context);
        if (!stampDockOpen(session) || stampDockBeside(media.size) != beside) {
          return const SizedBox.shrink();
        }
        final edge = BorderSide(color: EncoreColors.white(0.08));
        if (beside) {
          return Container(
            width: stampDockWidth,
            padding: EdgeInsets.only(
              top: media.padding.top,
              bottom: media.padding.bottom,
              right: media.padding.right,
            ),
            decoration: BoxDecoration(
              color: EncoreColors.ink,
              border: Border(left: edge),
            ),
            child: StampDock(session: session),
          );
        }
        return Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: (media.size.height * 0.46).clamp(300.0, 480.0),
            padding: EdgeInsets.only(bottom: media.padding.bottom),
            decoration: BoxDecoration(
              color: EncoreColors.ink.withValues(alpha: 0.97),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border(top: edge),
              boxShadow: const [
                BoxShadow(color: Color(0x80000000), blurRadius: 30),
              ],
            ),
            child: StampDock(session: session, side: false),
          ),
        );
      },
    );
  }
}
