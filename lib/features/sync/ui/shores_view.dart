import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device_name.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/sync_drive.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import '../run/sync_session.dart';
import 'lane_row.dart';
import 'lane_sheet.dart';
import 'options_dialog.dart';
import 'shore_parts.dart';
import 'shores_bars.dart';
import 'status_log.dart';
import 'sync_prefs.dart';

export 'shores_bars.dart' show confirmCancelSync;

/// "Two shores": this device on the left, the other side on the right,
/// and between them a lane for each kind of change, showing what crosses
/// each way. Tapping what crosses lists it, to search it and leave single
/// scores out; a few lanes can be switched off altogether. The
/// direction switch says which shore may change. Sync makes the changes,
/// with progress and the status log in place of the lanes.
///
/// Below 1000 px wide the shores become a thin strip above the lanes;
/// everything but the bottom bar scrolls, so short windows still work.
/// Sideways on a phone the bars are lower, and while syncing the strip
/// goes, for the log.
class ShoresView extends StatefulWidget {
  const ShoresView({
    required this.session,
    required this.mode,
    required this.prompter,
    required this.otherIcon,
    this.prefs,
    this.onAgain,
    this.onSignIn,
    this.onNothing,
    this.seesAllFiles = true,
    super.key,
  });

  final SyncSession session;
  final SyncMode mode;

  /// The cloud service shows files sync didn't write (see
  /// `SyncDrive.seesAllFiles`).
  final bool seesAllFiles;

  /// Asks the user to confirm warnings during a sync.
  final SyncPrompter Function() prompter;
  final IconData otherIcon;
  final SyncPrefs? prefs;

  /// "Sync again" after a sync ended (null: prepare this session again).
  final VoidCallback? onAgain;

  /// Signs the account in again, offered when the sync failed for that.
  final VoidCallback? onSignIn;

  /// Done, with nothing to sync: another device waits to hear it.
  final VoidCallback? onNothing;

  /// Narrower than this, the shores sit above the lanes.
  static const stackBelow = 1000.0;

  @override
  State<ShoresView> createState() => _ShoresViewState();
}

class _ShoresViewState extends State<ShoresView> {
  SyncPrefs get _prefs => widget.prefs ?? SyncPrefs.shared;
  SyncOptions get _options => _prefs.options(widget.mode);
  SyncSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _s.options = SyncRules.effective(_options, widget.mode);
    if (_s.phase == SyncPhase.idle) unawaited(_s.prepare());
  }

  void _set(SyncOptions o) {
    _prefs.setOptions(widget.mode, o);
    final before = _s.options;
    _s.options = SyncRules.effective(o, widget.mode);
    // Files replaced by hand are looked for as the folder is read.
    final reads = _s.options.checkChanged != before.checkChanged;
    unawaited(reads ? _s.prepare() : _s.replan());
    setState(() {});
  }

  void _seenHint() {
    if (!_prefs.hintSeen) _prefs.update(() => _prefs.hintSeen = true);
  }

  Future<void> _sync() async {
    _seenHint();
    await _s.run(widget.prompter());
    // Asked once.
    if (_options.doesMore && _s.phase == SyncPhase.done) {
      _set(_options.copyWith(doesMore: false));
    }
    if (mounted) setState(() {});
  }

  void _again() {
    if (widget.onAgain case final f?) return f();
    unawaited(_s.prepare());
  }

  bool get _running => switch (_s.phase) {
    SyncPhase.running ||
    SyncPhase.done ||
    SyncPhase.failed ||
    SyncPhase.cancelled => true,
    _ => false,
  };

  bool get _sideways => PhoneScreen.sideways(context);

  /// The height of the bottom bar's main button.
  double get _barHeight => _sideways ? 44 : 52;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) => LayoutBuilder(
      builder: (context, c) {
        final stacked = c.maxWidth < ShoresView.stackBelow;
        final pad = c.maxWidth < 520 ? 12.0 : 24.0;
        final edge = _sideways ? 8.0 : 16.0;
        final middle = Padding(
          padding: EdgeInsets.fromLTRB(pad, edge, pad, edge),
          child: _running ? _runningBody(stacked) : _previewBody(stacked),
        );
        if (stacked) return middle;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _hereShore(),
            Expanded(child: middle),
            _thereShore(),
          ],
        );
      },
    ),
  );

  String get _other => _s.peer.name;

  Widget _hereShore({bool compact = false}) => Shore(
    icon: TablerIcons.device_tablet,
    name: DeviceName.current,
    scores: _s.hereScores,
    setlists: _s.hereSetlists,
    gets: _s.preview?.here.changes,
    end: false,
    compact: compact,
  );

  Widget _thereShore({bool compact = false}) => Shore(
    icon: widget.otherIcon,
    name: _other,
    scores: _s.thereScores,
    setlists: _s.thereSetlists,
    gets: _s.peer.readOnly ? null : _s.preview?.there.changes,
    end: true,
    compact: compact,
    color: EncoreColors.sky,
  );

  /// The shores as a thin strip (stacked layout).
  Widget _strip() => Row(
    children: [
      Expanded(child: _hereShore(compact: true)),
      const SizedBox(width: 16),
      Expanded(child: _thereShore(compact: true)),
    ],
  );

  Widget _header({required bool running, required bool small}) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 16,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          running ? l10n.syncSyncingTitle : l10n.syncWhatCrosses,
          style: EncoreText.serif(
            size: small ? TextSize.headline : TextSize.display,
          ),
        ),
        if (!running && widget.mode != SyncMode.backup)
          DirectionSwitch(
            value: _options.direction,
            mode: widget.mode,
            onChanged: (d) => _set(_options.copyWith(direction: d)),
          ),
      ],
    );
  }

  Widget _previewBody(bool stacked) {
    final l10n = context.l10n;
    final small = MediaQuery.sizeOf(context).width < 520;
    final plan = _s.preview;
    final reading = _s.phase == SyncPhase.reading || plan == null;
    final slivers = <Widget>[
      if (stacked)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _strip(),
          ),
        ),
      SliverToBoxAdapter(child: _header(running: false, small: small)),
      if (!_prefs.hintSeen)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.syncLanesTip,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.syncHintDismiss,
                  onPressed: _seenHint,
                  icon: const Icon(TablerIcons.x, size: 16),
                ),
              ],
            ),
          ),
        ),
      if (!reading && plan.keptInk.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              l10n.syncKeptInkPreview(plan.keptInk.length),
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.attention,
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
      if (_s.phase == SyncPhase.failed && plan == null)
        SliverFillRemaining(child: _log())
      else if (reading)
        SliverFillRemaining(hasScrollBody: false, child: _reading())
      else
        _lanes(plan),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: CustomScrollView(slivers: slivers)),
        SizedBox(height: _sideways ? 6 : 12),
        _bottomBar(),
      ],
    );
  }

  Widget _reading() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.l10n.syncReadingBoth,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _s.progress == 0 ? null : (_s.progress / 0.2).clamp(0, 1),
              minHeight: 6,
              backgroundColor: EncoreColors.fillActive,
              color: EncoreColors.amber,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _lanes(SyncPlan plan) {
    final full = _s.full ?? plan;
    final here = plan.here.lanes;
    final there = plan.there.lanes;
    final o = _s.options;
    int leftOut(Lane lane) => _s.leftOut.where((x) => x.lane == lane).length;
    return SliverList.separated(
      itemCount: Lane.values.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final lane = Lane.values[i];
        final hasAny =
            full.here.lanes[lane]!.isNotEmpty ||
            full.there.lanes[lane]!.isNotEmpty;
        return LaneRow(
          lane: lane,
          on: laneOn(lane, o),
          toHere: here[lane]!,
          toThere: there[lane]!,
          leftOut: leftOut(lane),
          onToggle: switch (laneToggled(lane, _options, widget.mode)) {
            null => null,
            final next => () {
              _seenHint();
              _set(next);
            },
          },
          onOpen: (side) {
            if (!hasAny) return;
            unawaited(
              showLaneSheet(context, session: _s, lane: lane, side: side),
            );
          },
        );
      },
    );
  }

  Widget _runningBody(bool stacked) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: _sideways
        ? [
            Row(
              spacing: 12,
              children: [
                Text(
                  context.l10n.syncSyncingTitle,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
                Expanded(child: _endBar()),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(child: _log()),
          ]
        : [
            if (stacked) ...[_strip(), const SizedBox(height: 14)],
            _header(
              running: true,
              small: MediaQuery.sizeOf(context).width < 520,
            ),
            const SizedBox(height: 12),
            Expanded(child: _log()),
            const SizedBox(height: 12),
            _endBar(),
          ],
  );

  Widget _log() => StatusLog(
    events: _s.log,
    progress: _s.progress,
    other: _other,
    failure: _s.failure,
  );

  Widget _bottomBar() {
    final l10n = context.l10n;
    final plan = _s.preview;
    final changes = plan?.changes ?? 0;
    final ready = _s.phase == SyncPhase.ready;
    final none = changes == 0;
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.end,
      children: [
        SoftButton(
          label: l10n.syncOptionsButton,
          icon: TablerIcons.adjustments,
          height: _sideways ? 44 : 48,
          onTap: () => showSyncOptions(
            context,
            mode: widget.mode,
            options: _options,
            seesAllFiles: widget.seesAllFiles,
            onChanged: _set,
          ),
        ),
        if (_s.upToDate && widget.onNothing != null) ...[
          Text(
            l10n.syncNothingToSync,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.emerald,
            ),
          ),
          AmberButton(
            label: l10n.commonDone,
            icon: TablerIcons.check,
            height: _barHeight,
            onTap: widget.onNothing,
          ),
        ] else
          AmberButton(
            label: !ready
                ? l10n.syncReadingShort
                : none
                ? (_s.mayFindMore ? l10n.syncTitle : l10n.syncNothingToSync)
                : l10n.syncChangesButton(changes),
            icon: TablerIcons.refresh,
            height: _barHeight,
            onTap: ready && (!none || _s.mayFindMore) ? _sync : null,
          ),
      ],
    );
  }

  Widget _endBar() {
    final l10n = context.l10n;
    return switch (_s.phase) {
      SyncPhase.running => Align(
        alignment: Alignment.centerRight,
        child: SoftButton(
          label: l10n.commonCancel,
          height: _sideways ? 44 : 48,
          onTap: () async {
            final ok = await confirmCancelSync(context);
            if (ok) _s.cancel();
          },
        ),
      ),
      _ => Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_s.report case final r? when _s.phase == SyncPhase.done) ...[
            Text(
              l10n.syncDoneSummary(r.here, r.there),
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.emerald,
              ),
            ),
            if (r.kept > 0)
              Text(
                l10n.syncLogKeptInk(r.kept),
                style: EncoreText.sans(
                  size: TextSize.body,
                  color: EncoreColors.attention,
                ),
              ),
          ],
          if (_s.failure case DriveError(problem: DriveProblem.auth)
              when widget.onSignIn != null) ...[
            SoftButton(
              label: l10n.syncAgain,
              icon: TablerIcons.refresh,
              height: _barHeight,
              onTap: _again,
            ),
            AmberButton(
              label: l10n.syncSignInAgain,
              icon: TablerIcons.login,
              height: _barHeight,
              onTap: widget.onSignIn,
            ),
          ] else
            AmberButton(
              label: l10n.syncAgain,
              icon: TablerIcons.refresh,
              height: _barHeight,
              onTap: _again,
            ),
        ],
      ),
    };
  }
}
