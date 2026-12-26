import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/earlier_versions.dart';
import '../../../../core/library/library.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/models/score.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart' show formatBytes;
import '../../../backup/widgets/inline_confirm.dart';
import '../../../import/cloud/cloud_accounts.dart';
import '../../../import/cloud/cloud_drive.dart';
import '../../../import/cloud/cloud_service.dart';
import '../../../import/cloud/cloud_source.dart';
import '../../../pages/page_editor_actions.dart';
import '../../../report/problem_messages.dart';
import '../../../trash/earlier_version_actions.dart';
import 'file_history.dart';
import 'file_tab_actions.dart';
import 'file_text.dart';
import 'replace_pdf.dart';

/// File pane of the score details: the PDF's history, newest first. A
/// newer copy in the cloud, once one is found; the PDF there is now, with
/// Replace, Share, Rearrange and Crop; the earlier versions kept, each
/// with Restore; and when the score was added, and where from.
class DetailsFile extends StatefulWidget {
  const DetailsFile({
    required this.score,
    required this.onReplace,
    this.actions = const FileTabActions(),
    super.key,
  });

  final Score score;

  /// Compares the score's PDF with a new one, before replacing it (null:
  /// the user is still to choose it).
  final ValueChanged<NewPdf?> onReplace;
  final FileTabActions actions;

  @override
  State<DetailsFile> createState() => _DetailsFileState();
}

class _DetailsFileState extends State<DetailsFile> {
  PdfFacts _facts = (bytes: null, searchable: null);

  /// The PDF [_facts] are of: the score's id and revision.
  (int, int)? _factsOf;

  /// Looking for a newer copy, or downloading it.
  bool _checking = false;
  CloudCheck? _check;
  Object? _checkFailed;

  /// The version whose other choices show, and the one Restore asks about.
  int? _more;
  int? _asking;
  bool _busy = false;

  /// The score as the library has it now.
  Score get _score => Library.shared.tryById(widget.score.id) ?? widget.score;

  /// The score that has the PDF: this one, or the book it's in.
  Score get _owner => pdfOwner(_score);

  void _readFacts(Score owner) {
    final of = (owner.id, Library.revisionOf(owner.id));
    if (_factsOf == of) return;
    _factsOf = of;
    unawaited(
      readPdfFacts(owner).then((facts) {
        if (mounted && _factsOf == of) setState(() => _facts = facts);
      }),
    );
  }

  void _guarded(VoidCallback change) {
    final guard = widget.actions.guard;
    guard == null ? change() : guard(change);
  }

  /// Runs a cloud request, saying so meanwhile and what went wrong after.
  Future<void> _ask(Future<void> Function() request) async {
    setState(() {
      _checking = true;
      _checkFailed = null;
    });
    try {
      await request();
    } on Object catch (e) {
      if (mounted) setState(() => _checkFailed = e);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _lookForNewer(CloudAccount account, PdfSource source) => unawaited(
    _ask(() async {
      _check = null;
      final found = await checkCloudCopy(account, source);
      if (mounted) setState(() => _check = found);
    }),
  );

  void _compareNewer(CloudNewer found, PdfSource source) {
    final l10n = context.l10n;
    unawaited(
      _ask(() async {
        final bytes = await found.drive.download(found.file);
        try {
          final to = await newPdf(
            bytes,
            source.copyWith(
              size: found.file.size,
              modified: found.file.modified,
            ),
          );
          if (mounted) widget.onReplace(to);
        } on UnreadablePdf catch (e) {
          if (mounted) showAppToast(context, unreadableText(l10n, e));
        }
      }),
    );
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    setState(() {
      _busy = true;
      _asking = null;
    });
    try {
      await work();
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'using an earlier version',
        e,
        stack,
        l10n.trashVersionFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _restore(EarlierVersion v) => _guarded(
    () => unawaited(
      _run(() async {
        final newest = EarlierVersions.shared.all.firstOrNull?.id ?? 0;
        final restored = await withPagesInHand(
          v,
          () => restoreEarlierVersion(v),
        );
        if (!restored || !mounted) return;
        _check = null;
        // The one it replaced, just kept: Undo swaps them back.
        final replaced = EarlierVersions.shared.all
            .where((x) => x.uid == v.uid && x.id > newest)
            .firstOrNull;
        if (replaced == null) return;
        final l10n = context.l10n;
        final overlay = appOverlay(context);
        showUndoToast(
          context,
          l10n.fileRestored,
          () => unawaited(undoRestore(replaced, overlay, l10n)),
          about: pagesToast(_owner.id),
        );
      }),
    ),
  );

  void _separate(EarlierVersion v) {
    final title = context.l10n.trashVersionName(_owner.title);
    unawaited(
      _run(() async {
        final made = await earlierVersionAsScore(v, title: title);
        if (mounted) widget.actions.onOpenScore?.call(made);
      }),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      EarlierVersions.shared,
      PdfSources.shared,
      CloudAccounts.shared,
    ]),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final l10n = context.l10n;
    final owner = _owner;
    _readFacts(owner);
    final now = PdfSources.shared.of(owner.uid);
    final first = PdfSources.shared.firstOf(owner.uid);
    final account = accountOf(now);
    final newer = switch (_check) {
      final CloudNewer n when now != null => n,
      _ => null,
    };
    final check = now == null || account == null || newer != null
        ? null
        : _checkLink(l10n, account, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (owner.id != widget.score.id) _bookLine(l10n, owner),
        if (newer != null) _newer(l10n, newer, now!),
        HistoryEntry(
          dot: HistoryDot.now,
          first: newer == null,
          title: l10n.fileNow(
            now == null || now.name.isEmpty ? l10n.filePdf : now.name,
          ),
          details: [
            [
              l10n.commonPageCount(owner.pages),
              if (_facts.bytes case final bytes?)
                formatBytes(bytes, l10n.localeName),
              if (_facts.searchable case final words?)
                words ? l10n.fileSearchable : l10n.fileNotSearchable,
            ].join(' · '),
            if (now != first) sourceText(l10n, now),
          ],
          // One amber button at a time: Compare, while there's a newer copy.
          action: newer != null
              ? _soft(l10n.fileReplace, TablerIcons.replace, _replace)
              : AmberButton(
                  label: l10n.fileReplace,
                  icon: TablerIcons.replace,
                  height: 38,
                  radius: 10,
                  onTap: _replace,
                ),
          below: _tools(l10n, now == first ? null : check),
        ),
        for (final v in EarlierVersions.shared.all)
          if (v.uid == owner.uid) _version(l10n, owner, v),
        HistoryEntry(
          dot: HistoryDot.past,
          last: true,
          title: switch (owner.addedAt) {
            final at? => l10n.fileAdded(fileDate(l10n, at)),
            null => l10n.fileAddedUnknown,
          },
          details: [sourceText(l10n, first)],
          below: now == first ? check : null,
        ),
      ],
    );
  }

  /// Null while the PDF is still downloading from a restore.
  VoidCallback? get _replace => _busy || ArrivingScores.has(_owner)
      ? null
      : () => _guarded(() => widget.onReplace(null));

  Widget _newer(AppLocalizations l10n, CloudNewer newer, PdfSource now) =>
      HistoryEntry(
        dot: HistoryDot.newer,
        first: true,
        title: l10n.fileNewer(sourcePlace(l10n, now)),
        details: [
          [
            if (newer.file.modified case final at?)
              l10n.fileNewerChanged(fileDate(l10n, at)),
            if (newer.file.size case final bytes?)
              formatBytes(bytes, l10n.localeName),
          ].join(' · '),
          ?_failure(l10n),
        ],
        action: AmberButton(
          label: _checking ? l10n.fileChecking : l10n.fileCompare,
          height: 38,
          radius: 10,
          onTap: _checking
              ? null
              : () => _guarded(() => _compareNewer(newer, now)),
        ),
      );

  Widget _bookLine(AppLocalizations l10n, Score book) {
    final s = _score;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 12,
        children: [
          AppIcon(
            TablerIcons.book,
            size: 18,
            color: EncoreColors.textSecondary,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.fileBookPages(
                    s.to - s.from + 1,
                    s.from + 1,
                    book.title,
                    s.to + 1,
                  ),
                  style: EncoreText.sans(size: TextSize.callout),
                ),
                Text(l10n.fileBookNote, style: _small),
              ],
            ),
          ),
          if (widget.actions.onOpenScore case final open?)
            _soft(l10n.fileBookOpen, null, () => open(book)),
        ],
      ),
    );
  }

  Widget _tools(AppLocalizations l10n, Widget? check) {
    final a = widget.actions;
    final here = !Library.isMissing(_owner);
    final buttons = [
      if (a.onShare case final share? when here)
        _soft(l10n.fileShare, TablerIcons.share, share),
      if (a.onRearrange case final rearrange? when here)
        _soft(
          _score.isItem ? l10n.fileRearrangeBook : l10n.toolsRearrange,
          TablerIcons.layout_grid,
          rearrange,
        ),
      if (a.onCrop case final crop? when here)
        _soft(l10n.toolsCrop, TablerIcons.crop, crop),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?check,
        if (buttons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: buttons),
          ),
      ],
    );
  }

  Widget _version(AppLocalizations l10n, Score owner, EarlierVersion v) {
    final days = DateTime.now().difference(v.keptSince).inDays;
    final pieces = Library.shared.itemsOf(owner).length;
    return HistoryEntry(
      key: ValueKey(v.id),
      dot: HistoryDot.past,
      title: l10n.fileUntil(fileDate(l10n, v.changedAt)),
      details: [
        [
          l10n.commonPageCount(v.pages),
          formatBytes(v.bytes, l10n.localeName),
          l10n.fileDaysLeft(
            (Library.keepDays - days).clamp(0, Library.keepDays),
          ),
        ].join(' · '),
      ],
      action: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          _soft(
            l10n.trashVersionRestore,
            null,
            _busy
                ? null
                : pieces > 0
                ? () => setState(() => _asking = v.id)
                : () => _restore(v),
          ),
          if (widget.actions.onOpenScore != null)
            RoundIconButton(
              icon: TablerIcons.dots,
              tooltip: l10n.commonMore,
              size: 36,
              iconSize: 16,
              background: Colors.transparent,
              onTap: () => setState(() => _more = _more == v.id ? null : v.id),
            ),
        ],
      ),
      below: _asking == v.id
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InlineConfirm(
                message: l10n.fileChangesBook(pieces, owner.title),
                confirmLabel: l10n.trashVersionRestore,
                onCancel: () => setState(() => _asking = null),
                onConfirm: () => _restore(v),
              ),
            )
          : _more == v.id
          ? Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _soft(
                  l10n.trashVersionSeparate,
                  null,
                  _busy ? null : () => _separate(v),
                ),
              ),
            )
          : null,
    );
  }

  /// Check for a newer copy, then what it found.
  Widget _checkLink(
    AppLocalizations l10n,
    CloudAccount account,
    PdfSource source,
  ) {
    final said = _checking
        ? l10n.fileChecking
        : _failure(l10n) ??
              switch (_check) {
                CloudUpToDate() => l10n.fileUpToDate,
                CloudGone() => l10n.fileGone(sourcePlace(l10n, source)),
                _ => null,
              };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tap(
          onTap: _checking ? null : () => _lookForNewer(account, source),
          radius: 8,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              l10n.fileCheckNewer,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w600,
                color: _checking
                    ? EncoreColors.disabledText
                    : EncoreColors.amber,
              ),
            ),
          ),
        ),
        if (said != null) Text(said, style: _small),
      ],
    );
  }

  String? _failure(AppLocalizations l10n) => switch (_checkFailed) {
    final e? => cloudErrorText(l10n, e),
    null => null,
  };

  TextStyle get _small => EncoreText.sans(
    size: TextSize.footnote,
    color: EncoreColors.textTertiary,
  );

  Widget _soft(String label, IconData? icon, VoidCallback? onTap) => SoftButton(
    label: label,
    icon: icon,
    height: 38,
    radius: 10,
    horizontal: 14,
    onTap: onTap,
  );
}
