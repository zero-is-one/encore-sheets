import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/earlier_versions.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../pages/page_editor_actions.dart';
import '../../report/problem_messages.dart';
import '../../trash/earlier_version_actions.dart';
import '../../trash/in_trash_toast.dart';
import '../marks/bookmark_items.dart';
import 'details_header.dart';
import 'details_midi.dart';
import 'details_properties.dart';
import 'details_sections.dart';
import 'file/details_file.dart';
import 'file/file_tab_actions.dart';
import 'file/replace_pdf.dart';
import 'file/replace_pdf_view.dart';

/// Sections of the score details, as tabs under its header.
enum DetailsSection {
  properties(TablerIcons.info_circle),
  setlists(TablerIcons.playlist),
  libraries(TablerIcons.books),
  midi(TablerIcons.adjustments_horizontal),
  file(TablerIcons.file_text);

  const DetailsSection(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    properties => l10n.detailsSectionProperties,
    setlists => l10n.detailsSectionSetlists,
    libraries => l10n.detailsSectionLibraries,
    // A brand name: the same in every language.
    midi => 'MIDI',
    file => l10n.detailsSectionFile,
  };
}

/// Score details popup (from the info button in the title dropdowns): a
/// header (cover, title, facts), the sections as tabs, and the chosen
/// section's pane across the full width, over a dimmed backdrop.
class ScoreDetailsCard extends StatefulWidget {
  const ScoreDetailsCard({
    required this.score,
    required this.onClose,
    this.onNewTab,
    this.onNewWindow,
    this.onPreview,
    this.onEditSetlist,
    this.fileActions = const FileTabActions(),
    this.page,
    this.pageCount,
    super.key,
  });

  final Score score;

  /// 0-based page open in the reader, and the document's page count; null
  /// when [score] isn't the one open.
  final int? page;
  final int? pageCount;
  final VoidCallback onClose;

  /// New tab, at the end of the tabs row (on a phone an icon beside the
  /// close button): the score in a new reader tab.
  /// Without it there is no New tab button.
  final VoidCallback? onNewTab;

  /// New window, beside New tab: the score in a window of its own. Without
  /// it (no score windows on this platform) there is no New window button.
  final VoidCallback? onNewWindow;

  /// The eye button over the header's cover: a look through the score's
  /// pages. Without it the cover is just a picture.
  final VoidCallback? onPreview;

  /// Setlists › New setlist with this: the reader closes the card and
  /// opens the new setlist in the setlist editor.
  final ValueChanged<Setlist>? onEditSetlist;

  /// What the File tab opens in the reader.
  final FileTabActions fileActions;

  @override
  State<ScoreDetailsCard> createState() => _ScoreDetailsCardState();
}

class _ScoreDetailsCardState extends State<ScoreDetailsCard> {
  DetailsSection _section = DetailsSection.properties;

  /// The PDF being compared with the score's, before it takes its place;
  /// [_picked]: from the file picker, so another can be chosen.
  NewPdf? _newPdf;
  bool _picked = false;

  /// Compares the score's PDF with [to], or with one the user chooses.
  Future<void> _compare(NewPdf? to) async {
    final l10n = context.l10n;
    final NewPdf? found;
    try {
      found = to ?? await pickNewPdf();
    } on UnreadablePdf catch (e) {
      if (mounted) showAppToast(context, unreadableText(l10n, e));
      return;
    } on Object catch (e, stack) {
      if (mounted) _failed(appOverlay(context), 'choosing a PDF', e, stack);
      return;
    }
    if (found == null || !mounted) return;
    setState(() {
      _newPdf = found;
      _picked = to == null;
    });
  }

  Future<void> _replace(Score owner, NewPdf to, int shift) async {
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    try {
      final lost = markedPagesLost(
        owner,
        matchedPages(old: owner.pages, pages: to.pages, shift: shift),
      );
      final before = await replaceScorePdf(owner, to, shift: shift);
      if (mounted) setState(() => _newPdf = null);
      if (overlay == null || !overlay.mounted) return;
      // The old PDF was missing: no earlier version was kept.
      if (before == null) {
        return showAppToastIn(
          overlay,
          lost > 0 ? l10n.fileReplacedLost : l10n.fileReplacedNoOld,
        );
      }
      showActionToastIn(
        overlay,
        l10n.fileReplaced,
        action: l10n.commonUndo,
        onAction: () => unawaited(_undoReplace(before, overlay)),
        about: pagesToast(owner.id),
      );
    } on Object catch (e, stack) {
      _failed(overlay, 'replacing a PDF', e, stack);
    }
  }

  static Future<void> _undoReplace(
    EarlierVersion before,
    OverlayState overlay,
  ) async {
    try {
      final undone = await withPagesInHand(
        before,
        () => undoToEarlierVersion(before),
      );
      if (undone || !overlay.mounted) return;
      sayScoreDeleted(overlay, before);
    } on Object catch (e, stack) {
      _failed(overlay, 'undoing a new PDF', e, stack);
    }
  }

  static void _failed(
    OverlayState? overlay,
    String where,
    Object e,
    StackTrace stack,
  ) {
    if (overlay == null || !overlay.mounted) return;
    showProblemToast(
      overlay,
      where,
      e,
      stack,
      overlay.context.l10n.fileReplaceFailed,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => _content(context),
  );

  /// The score was deleted, though it still plays in its setlists: nothing
  /// changed here would stay.
  bool get _inTrash => Library.shared.isTrashed(widget.score.id);

  Widget _recoverFirst() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(
            context.l10n.scoreInTrash,
            textAlign: TextAlign.center,
            style: EncoreText.sans(),
          ),
          AmberButton(
            label: context.l10n.trashRecover,
            icon: TablerIcons.arrow_back_up,
            onTap: () => recoverScore(widget.score.id),
          ),
        ],
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = PhoneScreen.either(context);
    // On a phone nearly the whole screen, clear of its notch.
    final insets = phone
        ? MediaQuery.paddingOf(context) + const EdgeInsets.all(12)
        : EdgeInsets.zero;
    final width = math.min(size.width - 32, 820.0);
    final height = phone ? size.height : math.min(size.height - 64, 680.0);
    final tabs = !_inTrash && _newPdf == null;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(color: EncoreColors.shadow),
          ),
        ),
        Center(
          child: Container(
            width: phone ? size.width : width,
            height: height,
            margin: insets,
            child: Semantics(
              label: context.l10n.detailsTitle,
              container: true,
              child: FrostedPanel(
                radius: 24,
                padding: EdgeInsets.zero,
                opacity: 0.97,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DetailsHeader(
                      score: widget.score,
                      page: widget.page,
                      pageCount: widget.pageCount,
                      onClose: widget.onClose,
                      onPreview: widget.onPreview,
                      onNewTab: phone && tabs ? widget.onNewTab : null,
                      onNewWindow: phone && tabs ? widget.onNewWindow : null,
                    ),
                    if (_inTrash)
                      Expanded(child: _recoverFirst())
                    else if (_newPdf case final to?)
                      Expanded(child: _replacing(to))
                    else ...[
                      DetailsTabs(
                        score: widget.score,
                        section: _section,
                        onSection: (s) => setState(() => _section = s),
                        onNewTab: phone ? null : widget.onNewTab,
                        onNewWindow: phone ? null : widget.onNewWindow,
                      ),
                      Expanded(child: _pane()),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _replacing(NewPdf to) {
    final score = Library.shared.tryById(widget.score.id) ?? widget.score;
    final owner = pdfOwner(score);
    return ReplacePdfView(
      score: owner,
      to: to,
      page: (score.isItem ? score.from : 0) + (widget.page ?? 0),
      onReplace: (shift) => _replace(owner, to, shift),
      onCancel: () => setState(() => _newPdf = null),
      onPickOther: _picked ? () => unawaited(_compare(null)) : null,
    );
  }

  Widget _pane() => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => SingleChildScrollView(
      padding: PhoneScreen.either(context)
          ? const EdgeInsets.all(16)
          : const EdgeInsetsDirectional.fromSTEB(28, 22, 28, 24),
      child: _sectionPane(),
    ),
  );

  Widget _sectionPane() => switch (detailsShown(_section)) {
    DetailsSection.properties => DetailsProperties(
      key: ValueKey(widget.score.id),
      score: widget.score,
    ),
    DetailsSection.setlists => DetailsSetlists(
      score: widget.score,
      onCreated: widget.onEditSetlist,
    ),
    DetailsSection.libraries => DetailsLibraries(score: widget.score),
    DetailsSection.midi => DetailsMidi(scoreId: widget.score.id),
    DetailsSection.file => DetailsFile(
      key: ValueKey(widget.score.id),
      score: widget.score,
      onReplace: (to) => unawaited(_compare(to)),
      actions: widget.fileActions,
    ),
  };
}

/// Whether [section]'s tab shows: Libraries only while there is more than
/// one library.
bool detailsHasTab(DetailsSection section) =>
    section != DetailsSection.libraries || !Library.shared.hasOneLibrary;

/// The section shown for [section]: Properties when its tab has gone (the
/// libraries dropped to one while it was open).
DetailsSection detailsShown(DetailsSection section) =>
    detailsHasTab(section) ? section : DetailsSection.properties;
