import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/reader_segmented.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';
import 'stamp_maker_draw.dart';
import 'stamp_maker_picture.dart';
import 'stamp_maker_text.dart';
import 'stamp_tabs.dart';
import 'stamps.dart';

/// Opens the stamp maker in the stamps panel, on its Text tab with
/// [text] typed (e.g. a search that found nothing).
void openStampMaker({String text = ''}) {
  stampMaker.value = StampDraft(text: text);
  StampPrefs.shared.setCompact(false);
}

/// Closes the stamp maker, back to the palette.
void closeStampMaker() => stampMaker.value = null;

/// Saves [draft] as one of the user's stamps, stars it (so it's in the
/// strip) and picks it, then closes the maker on the Mine tab.
CustomStamp saveDraft(
  StampDraft draft,
  AnnotationSession session,
  AppLocalizations l10n,
) {
  final made = draft.save(
    CustomStamps.shared,
    drawingName: l10n.annotationStampNameDrawing,
    pictureName: l10n.annotationStampNamePicture,
  );
  final prefs = StampPrefs.shared;
  if (!prefs.isFavourite(made.id)) prefs.toggleFavourite(made.id);
  stampPaletteTab = mineTab;
  session.update(() => session.stamp = made.id);
  closeStampMaker();
  return made;
}

/// The stamps panel while making a stamp: Back, the Text / Draw / Picture
/// tabs, the chosen tab's editor, a name, and Save.
class StampMaker extends StatelessWidget {
  const StampMaker({required this.draft, required this.session, super.key});

  final StampDraft draft;
  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final d = draft;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ToolbarButton(
                  icon: TablerIcons.chevron_left,
                  tooltip: l10n.commonBack,
                  directional: true,
                  onTap: closeStampMaker,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    l10n.annotationStampNew,
                    style: EncoreText.sans(size: 15, weight: FontWeight.w600),
                  ),
                ),
                AmberButton(
                  label: l10n.commonSave,
                  icon: TablerIcons.check,
                  height: 34,
                  radius: 10,
                  horizontal: 12,
                  onTap: d.canSave ? () => saveDraft(d, session, l10n) : null,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ReaderSegmented(
              height: 36,
              options: [
                (null, l10n.annotationStampMakerText),
                (null, l10n.annotationStampMakerDraw),
                (null, l10n.annotationStampMakerPicture),
              ],
              selected: d.mode.index,
              onSelect: (i) => d.set(() => d.mode = MakerMode.values[i]),
            ),
            const SizedBox(height: 10),
            switch (d.mode) {
              MakerMode.text => StampTextEditor(draft: d),
              MakerMode.draw => StampDrawPad(draft: d),
              MakerMode.picture => StampPicturePane(draft: d),
            },
            if (d.mode != MakerMode.text) ...[
              const SizedBox(height: 10),
              _NameField(draft: d),
            ],
          ],
        );
      },
    );
  }
}

class _NameField extends StatefulWidget {
  const _NameField({required this.draft});

  final StampDraft draft;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _name = TextEditingController(text: widget.draft.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(10),
    ),
    child: TextField(
      controller: _name,
      onChanged: (t) => widget.draft.name = t,
      style: EncoreText.sans(size: 14),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: context.l10n.annotationStampNameHint,
        hintStyle: EncoreText.sans(size: 14, color: EncoreColors.white(0.35)),
      ),
    ),
  );
}
