import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/unsaved_work.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/reader_segmented.dart';
import '../annotation_session.dart';
import '../rail/option_controls.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';
import 'stamp_maker_picture.dart';
import 'stamp_maker_text.dart';
import 'stamp_on_page.dart';
import 'stamp_studio_pad.dart';
import 'stamp_tabs.dart';
import 'stamps.dart';

/// Opens the stamp maker: on Draw, or on Text with [text] typed (e.g. a
/// search that found nothing). Without [text], goes on with the stamp left
/// unfinished ([leaveStampMaker]), if any.
void openStampMaker({String text = ''}) {
  final left = text.isEmpty ? _left : null;
  if (left != null) _left = null;
  stampMaker.value = left ?? StampDraft(text: text);
}

/// The stamp the maker was taken away from, for when it opens next.
StampDraft? _left;

/// Markup ended with the maker open (it locked, say): it closes, and what
/// was begun is there when it opens again.
void leaveStampMaker() {
  final draft = stampMaker.value;
  if (draft == null) return;
  if (draft.begun) _left = draft;
  closeStampMaker();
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
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      return Stack(
        children: [
          const ModalBarrier(color: Color(0x8C0A0A0E), dismissible: false),
          SafeArea(
            child: Center(
              child: Padding(
                // Clear of the on-screen keyboard: the reader doesn't make
                // room for it. The field being typed in scrolls into view.
                padding: const EdgeInsets.all(12)
                    .copyWith(bottom: 12 + keyboard),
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
/// Picture; then the same frame on every tab: the paper to make the stamp
/// on, a row of that tab's tools, the stamp on a strip of staff at
/// reading size with its Size, and its name.
class StampStudio extends StatefulWidget {
  const StampStudio({required this.draft, required this.session, super.key});

  final StampDraft draft;
  final AnnotationSession session;

  @override
  State<StampStudio> createState() => _StampStudioState();
}

class _StampStudioState extends State<StampStudio> {
  StampDraft get draft => widget.draft;
  AnnotationSession get session => widget.session;

  /// A leader or MIDI waits while the maker is open; a link, a file or
  /// closing the app asks.
  late final _making = Unfinished(() => draft.begun ? _askDiscard() : null);

  Future<bool> _askDiscard() async {
    final l10n = context.l10n;
    final discard = await confirmDestructive(
      context,
      title: l10n.browseDiscardEditsTitle,
      body: l10n.annotationStampDiscardBody,
      action: l10n.browseDiscardEdits,
      cancel: l10n.browseKeepEditing,
    );
    if (discard && mounted) {
      // Now, not once the sheet has gone: it isn't asked about again.
      UnsavedWork.setUnfinished(_making, on: false);
      closeStampMaker();
    }
    return discard || !mounted;
  }

  @override
  void initState() {
    super.initState();
    UnsavedWork.setUnfinished(_making, on: true);
  }

  @override
  void dispose() {
    UnsavedWork.setUnfinished(_making, on: false);
    super.dispose();
  }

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
        LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: makerPaperHeight(box.maxWidth),
            child: switch (d.mode) {
              MakerMode.draw => StudioPad(draft: d),
              MakerMode.text => StampTextPaper(draft: d),
              MakerMode.picture => StampPicturePaper(draft: d),
            },
          ),
        ),
        switch (d.mode) {
          MakerMode.draw => StudioDrawTools(draft: d),
          MakerMode.text => StampTextTools(draft: d),
          MakerMode.picture => StampPictureTools(draft: d),
        },
        const SizedBox(height: 2),
        StampOnPage(draft: d),
        OptionStepSlider(
          label: l10n.annotationStampSize,
          value: d.size,
          min: StampPrefs.minSize,
          max: StampPrefs.maxSize,
          step: StampPrefs.sizeStep,
          shown: '${d.size.round()}',
          onChanged: (v) => d.set(() => d.size = v),
        ),
        _NameField(draft: d),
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

  /// What the stamp is called when no name is typed (see
  /// [StampDraft.save]).
  String _defaultName(AppLocalizations l10n) {
    final d = widget.draft;
    return switch (d.mode) {
      MakerMode.text when d.text.trim().isNotEmpty => d.text.trim(),
      MakerMode.text => l10n.annotationStampNameHint,
      MakerMode.draw => l10n.annotationStampNameDrawing,
      MakerMode.picture => l10n.annotationStampNamePicture,
    };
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
              hintText: _defaultName(context.l10n),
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
