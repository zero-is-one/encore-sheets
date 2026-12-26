import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/widgets/choice_menu.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../../share/widgets/text_segmented.dart';
import '../cloud/widgets/cloud_dialog.dart';
import '../import_options.dart';
import '../job/import_naming.dart';
import '../job/import_units.dart';
import '../job/pdf_title.dart';
import '../naming/first_page.dart';
import 'import_group_fields.dart';
import 'import_title_field.dart';

/// Asks how to import [files], starting from the options used last time
/// and [groups] (by default, the setlist being played). Returns the
/// choices (the lasting ones saved), or null if cancelled.
Future<ImportOptions?> askImportOptions(
  BuildContext context,
  List<XFile> files, {
  ImportGroups? groups,
  Library? library,
}) async {
  final lib = library ?? Library.shared;
  // One of another library isn't offered, so it isn't picked either.
  final active = lib.visibleSetlists
      .where((l) => l.id == lib.activeSetlistId)
      .firstOrNull;
  final options = await showCloudDialog<ImportOptions>(
    context,
    maxWidth: 480,
    maxHeight: 720,
    child: ImportOptionsForm(
      files: files,
      initial: ImportOptions.saved.copyWith(
        groups:
            groups ?? ImportGroups(setlists: [if (active != null) active.id]),
      ),
      library: lib,
    ),
  );
  options?.save();
  return options;
}

/// The Import Settings dialog's content, on two tabs. Titles & pages:
/// naming, the title (one score only), the PDF's own title, pages and
/// files already in the library. Add to: the groups the new scores join
/// (a new setlist among them) and what happens afterwards (one score
/// only). Both tabs take the taller one's height, so switching doesn't
/// resize the dialog. Options that can't apply to [files] are left out.
class ImportOptionsForm extends StatefulWidget {
  const ImportOptionsForm({
    required this.files,
    required this.initial,
    required this.library,
    super.key,
  });

  final List<XFile> files;
  final ImportOptions initial;
  final Library library;

  @override
  State<ImportOptionsForm> createState() => _ImportOptionsFormState();
}

class _ImportOptionsFormState extends State<ImportOptionsForm> {
  late ImportOptions _o = widget.initial.copyWith(title: '');
  final _title = TextEditingController();

  /// The title was typed (not just filled in from the file name).
  bool _titleEdited = false;

  /// The one PDF's own title, once read; null if it has none (or not yet).
  String? _pdfTitle;

  /// The title printed on the one score's first page, once it's read ('' if
  /// none was found); null when it isn't looked for (yet).
  String? _printed;
  bool _readingPage = false;

  /// Some files' names say nothing, so their pages are read.
  late final _unnamed = importUnits(
    widget.files,
    joinImages: true,
  ).any(namesNeedReading);

  /// The tab showing: 0 Titles & pages, 1 Add to.
  int _tab = 0;

  late final _kinds = {for (final f in widget.files) ImportKind.of(f.name)};
  late final _images = widget.files
      .where((f) => ImportKind.of(f.name) == ImportKind.image)
      .length;

  bool get _hasPdf => _kinds.contains(ImportKind.pdf);

  /// The one score the import makes, if it makes one (so it can be titled
  /// and opened).
  ImportUnit? get _single =>
      switch (importUnits(widget.files, joinImages: _o.joinImages)) {
        [final u] when u.kind != ImportKind.package => u,
        _ => null,
      };

  @override
  void initState() {
    super.initState();
    _fillTitle();
    unawaited(_readPdfTitle());
    unawaited(_readPage());
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  /// Puts the title the import will use in the field, unless one was typed:
  /// the PDF's own title when that's on and it has one, else the one read
  /// off the page, else the file name's.
  void _fillTitle() {
    if (_titleEdited) return;
    if (_single case final u?) {
      final own = _pdfTitle;
      _title.text = own != null && _o.pdfTitle && u.kind == ImportKind.pdf
          ? own
          : _o.readNames && (_printed ?? '').isNotEmpty && namesNeedReading(u)
          ? _printed!
          : nameFromFile(u.fileName, _o.naming).title;
    }
  }

  /// Reads the one PDF's own title, away from the UI, then shows it.
  Future<void> _readPdfTitle() async {
    final u = _single;
    if (u == null || u.kind != ImportKind.pdf) return;
    String? title;
    try {
      title = await compute(pdfTitle, await u.files.single.readAsBytes());
    } on Object {
      return;
    }
    if (!mounted || title == null || title.trim().isEmpty) return;
    setState(() {
      _pdfTitle = title;
      _fillTitle();
    });
  }

  /// Reads the title off the one score's first page, if its name says
  /// nothing, then shows it. Only once, whatever options are changed.
  Future<void> _readPage() async {
    final u = _single;
    if (u == null || !_o.readNames || _readingPage || !namesNeedReading(u)) {
      return;
    }
    _readingPage = true;
    final names = await readUnitNames(u);
    if (!mounted) return;
    setState(() {
      _printed = names.title;
      _fillTitle();
    });
  }

  void _set(ImportOptions o) {
    setState(() {
      _o = o;
      _fillTitle();
    });
    unawaited(_readPage());
  }

  void _import() =>
      Navigator.of(context)
          .pop(_o.copyWith(title: _titleEdited ? _title.text.trim() : ''));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final single = _single;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudDialogTitle(l10n.importOptionsTitle),
        const SizedBox(height: 12),
        TextSegmented(
          options: [
            l10n.importOptionsTabFile,
            l10n.importOptionsTabAddTo(_o.groups.count),
          ],
          selected: _tab,
          onSelect: (i) => setState(() => _tab = i),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 4),
            // Sized to the taller tab, so switching keeps the height.
            child: IndexedStack(
              index: _tab,
              children: [_fileTab(l10n, single), _addToTab(l10n, single)],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: () => Navigator.of(context).pop(),
            ),
            AmberButton(
              label: l10n.importOptionsImport(widget.files.length),
              icon: TablerIcons.file_import,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: _import,
            ),
          ],
        ),
      ],
    );
  }

  /// Titles & pages: how the files are named and read.
  Widget _fileTab(AppLocalizations l10n, ImportUnit? single) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingsGroup(
        title: l10n.importOptionsSectionTitles,
        rows: [
          SettingsRow(
            icon: TablerIcons.forms,
            label: l10n.importOptionsNaming,
            value: _o.naming.label(l10n),
            choices: MenuChoice.of(
              TitleRule.values,
              current: _o.naming,
              label: (v) => v.label(l10n),
              hint: (v) => v.hint(l10n),
              onPick: (v) => _set(_o.copyWith(naming: v)),
            ),
          ),
          if (single != null)
            ImportTitleField(
              controller: _title,
              onChanged: (_) => _titleEdited = true,
            ),
          if (_hasPdf)
            SettingsRow(
              icon: TablerIcons.file_info,
              label: l10n.importOptionsPdfTitle,
              toggle: _o.pdfTitle,
              onToggle: () => _set(_o.copyWith(pdfTitle: !_o.pdfTitle)),
            ),
          if (_unnamed)
            SettingsRow(
              icon: TablerIcons.text_scan_2,
              label: l10n.importOptionsReadNames,
              toggle: _o.readNames,
              onToggle: () => _set(_o.copyWith(readNames: !_o.readNames)),
            ),
        ],
      ),
      SettingsGroup(
        title: l10n.importOptionsSectionPages,
        rows: [
          if (_images > 1)
            SettingsRow(
              icon: TablerIcons.photo_plus,
              label: l10n.importOptionsJoinImages,
              toggle: _o.joinImages,
              onToggle: () => _set(_o.copyWith(joinImages: !_o.joinImages)),
            ),
          SettingsRow(
            icon: TablerIcons.crop,
            label: l10n.importOptionsAutoCrop,
            toggle: _o.autoCrop,
            onToggle: () => _set(_o.copyWith(autoCrop: !_o.autoCrop)),
          ),
          if (_hasPdf)
            SettingsRow(
              icon: TablerIcons.bookmarks,
              label: l10n.importOptionsOutline,
              toggle: _o.outlineBookmarks,
              onToggle: () =>
                  _set(_o.copyWith(outlineBookmarks: !_o.outlineBookmarks)),
            ),
          SettingsRow(
            icon: TablerIcons.copy,
            label: l10n.importOptionsDuplicates,
            value: _o.duplicates.label(l10n),
            choices: MenuChoice.of(
              DuplicateRule.values,
              current: _o.duplicates,
              label: (v) => v.label(l10n),
              hint: (v) => v.hint(l10n),
              onPick: (v) => _set(_o.copyWith(duplicates: v)),
            ),
          ),
        ],
      ),
    ],
  );

  /// Add to: the groups the new scores join, and what happens afterwards.
  Widget _addToTab(AppLocalizations l10n, ImportUnit? single) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingsGroup(
        title: l10n.importOptionsSectionAddTo,
        rows: importGroupFields(
          l10n,
          widget.library,
          _o.groups,
          (g) => _set(_o.copyWith(groups: g)),
        ),
      ),
      if (single != null)
        SettingsGroup(
          title: l10n.importOptionsAfter,
          rows: [
            SettingsRow(
              icon: TablerIcons.player_play,
              label: l10n.importOptionsAfterLabel,
              value: _o.after.label(l10n),
              choices: MenuChoice.of(
                AfterImport.values,
                current: _o.after,
                label: (v) => v.label(l10n),
                onPick: (v) => _set(_o.copyWith(after: v)),
              ),
            ),
          ],
        ),
    ],
  );
}
