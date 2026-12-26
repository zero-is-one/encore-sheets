import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/pick_pdf.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../reader/annotation/ink/ink_text_dialog.dart';
import '../../../reader/settings/pages/ask_passcode.dart';
import '../../../reader/settings/restrictions.dart';
import '../../../report/problem_messages.dart';
import '../../cloud/widgets/cloud_dialog.dart';
import '../own_papers.dart';
import '../paper.dart';
import '../paper_pdf.dart';
import 'paper_grid.dart';
import 'paper_pages_field.dart';
import 'paper_picture.dart';

/// Blank pages to make a score of, or to insert into one: their [pdf],
/// what the score is called and the paper's name.
typedef BlankPages = ({Uint8List pdf, int pages, String title, String paper});

/// A PDF picked to become paper.
typedef PickedPaper = ({String name, Uint8List bytes, int pages});

/// Asks which blank paper and how many pages, for a new score or, with
/// [insert], for pages added to one. Null when closed.
Future<BlankPages?> askBlankPages(
  BuildContext context, {
  bool insert = false,
  Future<PickedPaper?> Function() pick = pickPaper,
}) => showCloudDialog<BlankPages>(
  context,
  maxWidth: 900,
  maxHeight: 720,
  child: PaperDialog(insert: insert, pick: pick),
);

/// Picks a PDF for "Add your PDF"; null when cancelled. Throws when it
/// can't be opened.
Future<PickedPaper?> pickPaper() async {
  final f = await pickPdf();
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final doc = await PdfDocument.openData(bytes);
  final pages = doc.pages.length;
  await doc.dispose();
  if (pages == 0) throw const FormatException('No pages');
  return (
    name: f.name
        .replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .trim(),
    bytes: bytes,
    pages: pages,
  );
}

/// The Blank templates window: the papers as pictures, a title and how many
/// pages. The chosen paper shows large beside them when there's room.
class PaperDialog extends StatefulWidget {
  const PaperDialog({this.insert = false, this.pick = pickPaper, super.key});

  final bool insert;
  final Future<PickedPaper?> Function() pick;

  /// App windows at least this wide show the large page.
  static const wideFrom = 820.0;

  @override
  State<PaperDialog> createState() => _PaperDialogState();
}

class _PaperDialogState extends State<PaperDialog> {
  final _papers = OwnPapers.shared;
  final _title = TextEditingController();
  final _dialogs = OwnDialogs();
  late Paper _paper = _papers.lastUsed;
  int _pages = 2;

  /// The title was typed, so choosing another paper leaves it.
  bool _typed = false;
  bool _adding = false;
  bool _making = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _nameAfterPaper();
  }

  @override
  void dispose() {
    _title.dispose();
    // Closed from under them (Rearrange locked).
    WidgetsBinding.instance.addPostFrameCallback((_) => _dialogs.close());
    super.dispose();
  }

  void _nameAfterPaper() {
    if (!_typed) _title.text = _paper.label(context.l10n);
  }

  void _select(Paper p) => setState(() {
    _paper = p;
    _nameAfterPaper();
  });

  Future<void> _add() async {
    final l10n = context.l10n;
    // From Rearrange, Import may still be locked.
    final open = await _dialogs.show(
      context,
      () => askPasscode(context, LockedTool.import),
    );
    if (!open || !mounted) return;
    setState(() => _adding = true);
    try {
      final f = await widget.pick();
      if (f == null) return;
      final name = f.name.isEmpty ? l10n.fileFromPaper : f.name;
      final p = await _papers.add(name, f.bytes, pages: f.pages);
      if (!mounted) return;
      _select(p);
      showAppToast(context, l10n.blankPaperNowYours(p.name));
    } on Object catch (e, stack) {
      if (mounted) {
        showProblemToast(
          appOverlay(context),
          'adding paper',
          e,
          stack,
          l10n.libraryImportFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _rename(OwnPaper p) async {
    final l10n = context.l10n;
    final name = await _dialogs.show(
      context,
      () => askInkText(
        context,
        initial: p.name,
        title: l10n.blankPaperNameTitle,
        action: l10n.commonSave,
        hint: l10n.blankPaperNameHint,
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    _papers.rename(p.uid, name.trim());
    final now = _papers.byUid(p.uid);
    if (mounted && now != null && _paper.key == p.uid) _select(now);
  }

  void _remove(OwnPaper p) {
    final index = _papers.items.indexWhere((x) => x.uid == p.uid);
    final chosen = _paper.key == p.uid;
    _papers.remove(p.uid);
    if (chosen) _select(_papers.lastUsed);
    showUndoToast(context, context.l10n.blankPaperRemoved(p.name), () {
      _papers.restore(p, index);
      final back = _papers.byUid(p.uid);
      if (mounted && chosen && back != null) _select(back);
    });
  }

  Future<void> _make() async {
    if (_making) return;
    final l10n = context.l10n;
    final name = _paper.label(l10n);
    final typed = _title.text.trim();
    setState(() => _making = true);
    try {
      final pages = _pages;
      final pdf = await paperPdf(_paper, pages);
      if (!mounted) return;
      _papers.lastUsed = _paper;
      final BlankPages made = (
        pdf: pdf,
        pages: pages,
        title: typed.isEmpty ? name : typed,
        paper: name,
      );
      closeOwnRoute(context, made);
    } on Object catch (e, stack) {
      if (!mounted) return;
      setState(() => _making = false);
      showProblemToast(
        appOverlay(context),
        'making blank pages',
        e,
        stack,
        l10n.blankPaperFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= PaperDialog.wideFrom;
    return ListenableBuilder(
      listenable: _papers,
      builder: (context, _) => SizedBox(
        width: wide ? 868 : 620,
        height: wide ? 560 : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            _header(context),
            if (wide) Expanded(child: _sideBySide()) else ..._stacked(),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: CloudDialogTitle(
            widget.insert ? l10n.blankPaperInsertTitle : l10n.blankPaperTitle,
          ),
        ),
        RoundIconButton(
          icon: TablerIcons.x,
          tooltip: l10n.commonClose,
          size: 32,
          iconSize: 14,
          background: EncoreColors.fillRaised,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _sideBySide() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      Expanded(child: SingleChildScrollView(child: _grid())),
      SizedBox(
        width: 290,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  // The page gets what the fields leave; over the keyboard
                  // there's none, and they scroll.
                  final fields = widget.insert ? 90.0 : 170.0;
                  final page = max(0.0, box.maxHeight - fields);
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: page < 90 ? 0 : page,
                          child: page < 90
                              ? null
                              : Center(child: PaperPicture(_paper)),
                        ),
                        const SizedBox(height: 12),
                        _fields(),
                      ],
                    ),
                  );
                },
              ),
            ),
            _button(),
          ],
        ),
      ),
    ],
  );

  List<Widget> _stacked() => [
    Flexible(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_grid(), const SizedBox(height: 16), _fields()],
        ),
      ),
    ),
    _button(),
  ];

  Widget _grid() => PaperGrid(
    own: _papers.items,
    selected: _paper.key,
    onSelect: _select,
    onAdd: _adding ? null : () => unawaited(_add()),
    onRename: (p) => unawaited(_rename(p)),
    onRemove: _remove,
  );

  Widget _fields() {
    final l10n = context.l10n;
    return Wrap(
      spacing: 24,
      runSpacing: 12,
      children: [
        if (!widget.insert)
          _labelled(
            l10n.blankPaperScoreTitle,
            SizedBox(
              width: 290,
              height: 44,
              child: TextField(
                controller: _title,
                onChanged: (_) => _typed = true,
                onSubmitted: (_) => unawaited(_make()),
                style: EncoreText.sans(size: TextSize.body),
                cursorColor: EncoreColors.amber,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: EncoreColors.fill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
        _labelled(
          l10n.blankPaperPages,
          PaperPagesField(
            pages: _pages,
            onChanged: (n) => setState(() => _pages = n),
          ),
        ),
      ],
    );
  }

  Widget _labelled(String label, Widget field) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(
        label,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textTertiary,
        ),
      ),
      field,
    ],
  );

  Widget _button() {
    final l10n = context.l10n;
    return AmberButton(
      label: widget.insert
          ? l10n.blankPaperInsert(_pages)
          : l10n.blankPaperMake,
      icon: widget.insert ? TablerIcons.plus : TablerIcons.file_music,
      expand: true,
      onTap: _making ? null : () => unawaited(_make()),
    );
  }
}
