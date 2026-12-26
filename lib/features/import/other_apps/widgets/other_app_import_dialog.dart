import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/app_work.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../report/problem_messages.dart';
import '../other_app.dart';
import 'other_app_result.dart';
import 'other_app_review.dart';

/// Takes in [backup], another app's library: first what it holds, with
/// each part to bring in or leave out, then progress, then what was added.
/// Nothing is written before the user confirms. A link may take the dialog
/// away while it imports: that goes on, and this returns once it's done.
Future<void> showOtherAppImport(BuildContext context, OtherAppBackup backup) =>
    _import(
      context,
      (onRun) => OtherAppImportView(backup: backup, onRun: onRun),
    );

/// As [showOtherAppImport], for a backup still being read ([reading]):
/// shows that it's reading, then the review, or that it can't be read.
Future<void> showOtherAppFile(
  BuildContext context,
  Future<OtherAppBackup> reading,
) => _import(
  context,
  (onRun) => OtherAppImportView(reading: reading, onRun: onRun),
);

Future<void> _import(
  BuildContext context,
  Widget Function(ValueChanged<Future<void>> onRun) view,
) async {
  Future<void>? running;
  await _show(context, view((run) => running = run));
  await running;
}

Future<void> _show(BuildContext context, Widget view) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: EncoreColors.scrim,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: FrostedPanel(padding: const EdgeInsets.all(16), child: view),
    ),
  ),
);

enum _Stage { reading, failed, review, titles, importing, done }

class OtherAppImportView extends StatefulWidget {
  const OtherAppImportView({this.backup, this.reading, this.onRun, super.key})
    : assert(backup != null || reading != null);

  final OtherAppBackup? backup;
  final Future<OtherAppBackup>? reading;

  /// Told of the import as it starts: done once it no longer needs its files.
  final ValueChanged<Future<void>>? onRun;

  @override
  State<OtherAppImportView> createState() => _OtherAppImportViewState();
}

class _OtherAppImportViewState extends State<OtherAppImportView> {
  late _Stage _stage = widget.backup == null ? _Stage.reading : _Stage.review;
  OtherAppBackup? _read;
  final _chosen = <OtherAppPart>{};
  var _collectionsOn = true;
  var _collectionsAs = CollectionsAs.tags;
  final _skip = <String>{};
  Timer? _timer;
  var _done = 0;

  /// Songs the real import goes through (null until it starts).
  int? _of;
  var _stopping = false;

  /// The import is reading the backup: it closes it when it's done.
  var _running = false;
  OtherAppResult? _result;

  OtherAppBackup get _backup => _read!;

  int get _total =>
      _chosen.contains(OtherAppPart.scores) ? _backup.newScores : 0;

  @override
  void initState() {
    super.initState();
    if (widget.backup case final b?) {
      _opened(b);
    } else {
      widget.reading!.then(
        (b) {
          if (!mounted) {
            unawaited(b.source?.dispose());
            return;
          }
          setState(() {
            _opened(b);
            _stage = _Stage.review;
          });
        },
        onError: (Object e) {
          debugPrint('Backup unreadable: $e');
          if (mounted) setState(() => _stage = _Stage.failed);
        },
      );
    }
  }

  void _opened(OtherAppBackup b) {
    _read = b;
    _chosen.addAll([
      for (final p in b.parts)
        if (p.chosenByDefault) p,
    ]);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (!_running) unawaited(_read?.source?.dispose());
    super.dispose();
  }

  void _toggle(OtherAppPart part) => setState(
    () => _chosen.contains(part) ? _chosen.remove(part) : _chosen.add(part),
  );

  void _next() {
    final askTitles =
        _stage == _Stage.review &&
        _chosen.contains(OtherAppPart.scores) &&
        _backup.sameTitles.isNotEmpty;
    if (askTitles) {
      setState(() => _stage = _Stage.titles);
    } else {
      _start();
    }
  }

  void _start() {
    setState(() => _stage = _Stage.importing);
    final source = _backup.source;
    if (source == null) return _pretend();
    final l10n = context.l10n;
    final choices = OtherAppChoices(
      parts: _chosen,
      collectionsAs: _backup.collections > 0 && _collectionsOn
          ? _collectionsAs
          : null,
      skipTitles: _skip,
      names: OtherAppNames(
        artist: l10n.importOtherCategoryArtist,
        book: l10n.importOtherCategoryBook,
        year: l10n.importOtherCategoryYear,
        sourceType: l10n.importOtherCategorySourceType,
        customGroup: l10n.importOtherCategoryGroup,
        collection: l10n.importOtherCategoryCollection,
        label: l10n.importOtherCategoryLabel,
        majorKey: l10n.detailsKeyMajor('{note}'),
        minorKey: l10n.detailsKeyMinor('{note}'),
      ),
    );
    final run = _run(source, choices);
    widget.onRun?.call(run);
    unawaited(run);
  }

  Future<void> _run(OtherAppSource source, OtherAppChoices choices) async {
    final l10n = context.l10n;
    final overlay = Navigator.of(context, rootNavigator: true).overlay;
    _running = true;
    try {
      final r = await AppWork.during(
        () => source.run(
          choices,
          progress: (p) {
            if (mounted) {
              setState(() {
                _done = p.done;
                _of = p.total;
              });
            }
          },
          cancelled: () => _stopping,
        ),
      );
      if (mounted) {
        setState(() {
          _result = r;
          _stage = _Stage.done;
        });
      } else {
        _sayUnseen(overlay, l10n, r);
      }
    } on Object catch (e, stack) {
      if (mounted) closeOwnRoute(context);
      showProblemToast(
        overlay,
        "importing another app's library",
        e,
        stack,
        l10n.libraryImportFailed,
      );
    } finally {
      _running = false;
      if (!mounted) await source.dispose();
    }
  }

  /// Says what an import did whose dialog a link took away, with the rest
  /// of its results a tap further.
  static void _sayUnseen(
    OverlayState? overlay,
    AppLocalizations l10n,
    OtherAppResult r,
  ) {
    if (overlay == null || !overlay.mounted) return;
    showActionToastIn(
      overlay,
      l10n.importOtherDone(r.scores, r.setlists),
      action: l10n.commonMore,
      onAction: () => unawaited(
        _show(
          overlay.context,
          Builder(
            builder: (context) => OtherAppResultView(
              scores: r.scores,
              setlists: r.setlists,
              result: r,
              onClose: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
  }

  /// Stand-in figures: runs on a timer and adds nothing.
  void _pretend() {
    final step = (_total / 60).ceil().clamp(1, 1 << 30);
    _timer = Timer.periodic(const Duration(milliseconds: 40), (t) {
      setState(() => _done = (_done + step).clamp(0, _total));
      if (_done < _total) return;
      t.cancel();
      setState(() => _stage = _Stage.done);
    });
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _stage != _Stage.importing,
    child: switch (_stage) {
      _Stage.reading => _reading(context),
      _Stage.failed => _failed(context),
      _Stage.review => _review(context),
      _Stage.titles => _titles(context),
      _Stage.importing => _importing(context),
      _Stage.done => OtherAppResultView(
        scores: _result?.scores ?? _total,
        setlists:
            _result?.setlists ??
            (_chosen.contains(OtherAppPart.setlists)
                ? _backup.count(OtherAppPart.setlists)
                : 0),
        result: _result,
        missingFiles: _backup.missingFiles,
        onClose: _close,
      ),
    },
  );

  TextStyle get _muted => EncoreText.sans(
    size: TextSize.footnote,
    color: EncoreColors.textTertiary,
  );

  Widget _reading(BuildContext context) => Row(
    spacing: 12,
    children: [
      const SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: EncoreColors.amber,
        ),
      ),
      Expanded(
        child: Text(
          context.l10n.importOtherReading,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w500,
          ),
        ),
      ),
    ],
  );

  Widget _failed(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Text(
        context.l10n.importOtherUnreadable,
        style: EncoreText.sans(size: TextSize.callout),
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: _button(context.l10n.commonClose, _close),
      ),
    ],
  );

  Widget _review(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        OtherAppHeading(app: _backup.app, name: _backup.name),
        OtherAppPartsList(
          backup: _backup,
          chosen: _chosen,
          onToggle: _toggle,
          collectionsOn: _collectionsOn,
          collectionsAs: _collectionsAs,
          onCollectionsOn: () =>
              setState(() => _collectionsOn = !_collectionsOn),
          onCollectionsAs: (a) => setState(() => _collectionsAs = a),
        ),
        if (_backup.onlyFiles)
          Text(
            l10n.importOtherOnlyFiles(_backup.app.label(l10n)),
            style: _muted,
          ),
        if (_scoresNote(l10n) case final note?) Text(note, style: _muted),
        _actions(
          _button(l10n.commonCancel, _close),
          _total > 0
              ? l10n.importOtherImportScores(_total)
              : l10n.importOtherImport,
          _chosen.isEmpty ? null : _next,
        ),
      ],
    );
  }

  /// What happens to scores the library already has: with Scores ticked,
  /// they aren't added again; unticked, the other parts go onto them and
  /// the rest are skipped.
  String? _scoresNote(AppLocalizations l10n) {
    final dupes = _backup.duplicates;
    if (_chosen.contains(OtherAppPart.scores)) {
      return dupes > 0 ? l10n.importOtherDuplicates(dupes) : null;
    }
    final perScore = _chosen.any(OtherAppChoices.perScoreParts.contains);
    return perScore ? l10n.importOtherScoresOff(dupes) : null;
  }

  Widget _titles(BuildContext context) {
    final l10n = context.l10n;
    final count = _total - _skip.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        OtherAppSameTitles(
          titles: _backup.sameTitles,
          skipped: _skip,
          onToggle: (t) => setState(
            () => _skip.contains(t) ? _skip.remove(t) : _skip.add(t),
          ),
        ),
        _actions(
          _button(
            l10n.commonBack,
            () => setState(() => _stage = _Stage.review),
          ),
          count > 0
              ? l10n.importOtherImportScores(count)
              : l10n.importOtherImport,
          _start,
        ),
      ],
    );
  }

  Widget _importing(BuildContext context) {
    final l10n = context.l10n;
    final number = formatCount(context);
    final total = _of ?? _total - _skip.length;
    final real = _backup.source != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.importOtherImporting,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              l10n.importOtherProgress(
                number(_done.clamp(0, total)),
                number(total),
              ),
              style: _muted,
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: total <= 0 ? null : (_done / total).clamp(0, 1),
            minHeight: 6,
            color: EncoreColors.amber,
            backgroundColor: EncoreColors.fillActive,
          ),
        ),
        Text(l10n.importOtherKeepOpen, style: _muted),
        if (real)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _button(
              l10n.importOtherStop,
              _stopping ? null : () => setState(() => _stopping = true),
            ),
          ),
      ],
    );
  }

  Widget _actions(Widget secondary, String label, VoidCallback? onTap) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    spacing: 8,
    children: [
      secondary,
      AmberButton(
        label: label,
        height: 38,
        radius: 10,
        fontSize: 13,
        horizontal: 16,
        onTap: onTap,
      ),
    ],
  );

  Widget _button(String label, VoidCallback? onTap) => SoftButton(
    label: label,
    height: 38,
    radius: 10,
    fontSize: 13,
    horizontal: 14,
    onTap: onTap,
  );
}
