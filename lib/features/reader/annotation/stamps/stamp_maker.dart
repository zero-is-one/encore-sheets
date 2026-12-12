import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/reader_segmented.dart';
import '../annotation_session.dart';
import 'stamp_draft.dart';
import 'stamp_maker_picture.dart';
import 'stamp_maker_text.dart';
import 'stamp_studio_color.dart';
import 'stamp_studio_pad.dart';
import 'stamp_studio_preview.dart';
import 'stamp_tabs.dart';
import 'stamps.dart';

/// Opens the stamp maker: on Draw, or on Text with [text] typed (e.g. a
/// search that found nothing).
void openStampMaker({String text = ''}) {
  stampMaker.value = StampDraft(text: text);
}

/// Closes the stamp maker without saving.
void closeStampMaker() => stampMaker.value = null;

/// Saves [draft] as one of the user's stamps, stars it and picks it, then
/// closes the maker; the stamps card opens on Mine.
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

/// The stamp maker over the reader while it's open: the score dimmed
/// behind, the studio sheet in front.
class StampStudioLayer extends StatelessWidget {
  const StampStudioLayer({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: stampMaker,
    builder: (context, draft, _) {
      if (draft == null) return const SizedBox.shrink();
      return Stack(
        children: [
          const ModalBarrier(color: Color(0x8C0A0A0E), dismissible: false),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 560,
                    maxHeight: 780,
                  ),
                  child: StampStudio(draft: draft, session: session),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// The stamp maker's sheet: Cancel, the title and Save; Draw, Text or
/// Picture; for a drawing, the tool strip beside the drawing area and
/// the colour block; the stamp previewed small, medium and large; and
/// its name.
class StampStudio extends StatelessWidget {
  const StampStudio({required this.draft, required this.session, super.key});

  final StampDraft draft;
  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): closeStampMaker,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            decoration: BoxDecoration(
              color: EncoreColors.ink,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: EncoreColors.divider),
              boxShadow: const [
                BoxShadow(color: EncoreColors.scrim, blurRadius: 60),
              ],
            ),
            child: ListenableBuilder(
              listenable: draft,
              builder: (context, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(l10n),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                      child: _body(l10n),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppLocalizations l10n) => Container(
    height: 54,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        Tap(
          onTap: closeStampMaker,
          radius: 9,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              l10n.commonCancel,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textPrimary,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            l10n.annotationStampNew,
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w600,
            ),
          ),
        ),
        AmberButton(
          label: l10n.commonSave,
          icon: TablerIcons.check,
          height: 34,
          radius: 10,
          horizontal: 14,
          onTap: draft.canSave ? () => saveDraft(draft, session, l10n) : null,
        ),
      ],
    ),
  );

  Widget _body(AppLocalizations l10n) {
    final d = draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        ReaderSegmented(
          height: 36,
          options: [
            (null, l10n.annotationStampMakerDraw),
            (null, l10n.annotationStampMakerText),
            (null, l10n.annotationStampMakerPicture),
          ],
          selected: switch (d.mode) {
            MakerMode.draw => 0,
            MakerMode.text => 1,
            MakerMode.picture => 2,
          },
          onSelect: (i) => d.set(
            () => d.mode = const [
              MakerMode.draw,
              MakerMode.text,
              MakerMode.picture,
            ][i],
          ),
        ),
        ...switch (d.mode) {
          MakerMode.draw => [
            LayoutBuilder(
              builder: (context, box) => SizedBox(
                height: ((box.maxWidth - 58) * 0.62).clamp(220.0, 330.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StudioToolStrip(draft: d),
                    const SizedBox(width: 10),
                    Expanded(child: StudioPad(draft: d)),
                  ],
                ),
              ),
            ),
            StudioPreview(draft: d),
            StudioColor(draft: d),
          ],
          MakerMode.text => [
            StampTextEditor(draft: d),
            StudioPreview(draft: d),
          ],
          MakerMode.picture => [
            StampPicturePane(draft: d),
            StudioPreview(draft: d),
          ],
        },
        if (d.mode != MakerMode.text) _NameField(draft: d),
        // The other way in: saving marks already on the page.
        Text(
          l10n.annotationStampMineEmpty,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
      ],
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
  void didUpdateWidget(_NameField old) {
    super.didUpdateWidget(old);
    // Revert empties the name.
    if (widget.draft.name != _name.text) _name.text = widget.draft.name;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Text(
          context.l10n.annotationStudioName.toUpperCase(),
          style: EncoreText.sans(
            size: TextSize.caption,
            weight: FontWeight.w600,
            color: EncoreColors.textTertiary,
          ).copyWith(letterSpacing: 0.5),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _name,
            onChanged: (t) => widget.draft.name = t,
            style: EncoreText.sans(size: TextSize.body),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: context.l10n.annotationStampNameHint,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
