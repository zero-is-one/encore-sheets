import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/pdf/page_shape.dart';
import '../annotation_session.dart';
import '../stamps/stamp_tabs.dart';
import '../stamps/stamps.dart';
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
    // Drawn in several colors, it keeps them; in one, it takes the stamps'.
    keepColours: {for (final i in ink) i.shownColor.toARGB32()}.length > 1,
  );
  StampPrefs.shared.used(made.id);
  stampPaletteTab = mineTab;
  s
    ..choose(AnnotationTool.stamps)
    ..update(() => s.stamp = made.id);
}
