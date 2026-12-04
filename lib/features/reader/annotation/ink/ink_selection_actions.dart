import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/pdf/page_shape.dart';
import '../../../../core/theme/encore_colors.dart';
import '../annotation_session.dart';
import '../stamps/stamp_tabs.dart';
import '../stamps/stamps.dart';
import '../toolbar_parts.dart';
import 'ink_model.dart';
import 'ink_text_dialog.dart';

/// Asks for a name and saves [ink] as one of the user's stamps, then
/// switches to the Stamps tool with it picked, so the next tap places it.
Future<void> saveAsStamp(
  BuildContext context,
  AnnotationSession s,
  List<InkItem> ink,
) async {
  if (ink.isEmpty) return;
  final name = await askInkText(
    context,
    title: context.l10n.annotationSaveAsStamp,
    action: context.l10n.commonSave,
    hint: context.l10n.annotationSaveAsStampHint,
  );
  if (name == null || name.trim().isEmpty) return;
  final page = s.inkPage;
  final made = CustomStamps.shared.add(
    name.trim(),
    ink,
    aspect: page == null ? letterAspect : s.ink?.aspectOn(page) ?? letterAspect,
  );
  StampPrefs.shared.used(made.id);
  stampPaletteTab = mineTab;
  s
    ..choose(AnnotationTool.stamps)
    ..update(() => s.stamp = made.id);
}

/// Copy, Cut, Delete, Save as stamp and recolour for ink chosen with
/// Select › Ink.
class InkSelectionActions extends StatelessWidget {
  const InkSelectionActions({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final ink = s.ink;
    final page = s.inkPage;
    if (ink == null || page == null) return const SizedBox.shrink();
    final items = ink.on(page);
    final chosen = [
      for (final n in s.inkSelection)
        if (n < items.length) items[n],
    ];

    void remove() {
      ink.setPage(page, [
        for (final (n, i) in items.indexed)
          if (!s.inkSelection.contains(n)) i,
      ]);
      s.update(() => s.inkSelection = {});
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        ToolbarPill(
          label: l10n.annotationSelectionCopy,
          onTap: () => s.update(() {
            s.copiedInk = chosen;
            s.inkSelection = {};
          }),
        ),
        ToolbarPill(
          label: l10n.annotationSelectionCut,
          onTap: () {
            s.update(() => s.copiedInk = chosen);
            remove();
          },
        ),
        ToolbarPill(label: l10n.commonDelete, onTap: remove),
        ToolbarPill(
          label: l10n.annotationSaveAsStamp,
          onTap: () => unawaited(saveAsStamp(context, s, chosen)),
        ),
        for (final c in quickColors)
          GestureDetector(
            onTap: () => ink.setPage(page, [
              for (final (n, i) in items.indexed)
                s.inkSelection.contains(n) ? i.recoloured(c) : i,
            ]),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: EncoreColors.white(0.6)),
              ),
            ),
          ),
      ],
    );
  }
}
