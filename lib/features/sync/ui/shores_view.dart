import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device_name.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import '../run/sync_session.dart';
import 'lane_row.dart';
import 'options_dialog.dart';
import 'shore_parts.dart';
import 'status_log.dart';
import 'sync_prefs.dart';
import 'sync_texts.dart';

/// "Two shores": this device on the left, the other side on the right,
/// and between them a lane for each kind of change, showing what crosses
/// each way. Switching a lane off leaves that kind out; the direction
/// switch says which shore may change. Sync makes the changes, with
/// progress and the status log in place of the lanes.
class ShoresView extends StatefulWidget {
  const ShoresView({
    required this.session,
    required this.mode,
    required this.prompter,
    required this.otherIcon,
    this.prefs,
    this.onAgain,
    this.seesAllFiles = true,
    super.key,
  });

  final SyncSession session;
  final SyncMode mode;

  /// The cloud service shows files sync didn't write (see
  /// `SyncDrive.seesAllFiles`).
  final bool seesAllFiles;

  /// Asks the user (merge questions, warnings) during a sync.
  final SyncPrompter Function() prompter;
  final IconData otherIcon;
  final SyncPrefs? prefs;

  /// "Sync again" after a sync ended (null: prepare this session again).
  final VoidCallback? onAgain;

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
    _s.options = SyncRules.effective(o, widget.mode);
    unawaited(_s.replan());
    setState(() {});
  }

  Future<void> _sync() async {
    await _s.run(widget.prompter());
    if (mounted) setState(() {});
  }

  void _again() {
    if (widget.onAgain case final f?) return f();
    unawaited(_s.prepare());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) => LayoutBuilder(
      builder: (context, c) =>
          c.maxWidth < 760 ? _narrow(context) : _wide(context),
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

  Widget _wide(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _hereShore(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: _middle(context, narrow: false),
        ),
      ),
      _thereShore(),
    ],
  );

  Widget _narrow(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _hereShore(compact: true)),
            const SizedBox(width: 12),
            Expanded(child: _thereShore(compact: true)),
          ],
        ),
        const SizedBox(height: 14),
        Expanded(child: _middle(context, narrow: true)),
      ],
    ),
  );

  Widget _middle(BuildContext context, {required bool narrow}) {
    final l10n = context.l10n;
    final running = switch (_s.phase) {
      SyncPhase.running ||
      SyncPhase.done ||
      SyncPhase.failed ||
      SyncPhase.cancelled => true,
      _ => false,
    };
    final header = Wrap(
      spacing: 16,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          running ? l10n.syncSyncingTitle : l10n.syncWhatCrosses,
          style: EncoreText.serif(size: narrow ? 26 : 32),
        ),
        if (!running && widget.mode != SyncMode.backup)
          DirectionSwitch(
            value: _options.direction,
            mode: widget.mode,
            onChanged: (d) => _set(SyncRules.withDirection(_options, d)),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 8),
        if (!running)
          Text(
            l10n.syncLanesHint,
            style: EncoreText.sans(size: 13, color: EncoreColors.white(0.6)),
          ),
        const SizedBox(height: 14),
        Expanded(child: running ? _log() : _lanes(narrow)),
        const SizedBox(height: 14),
        running ? _endBar(context) : _bottomBar(context),
      ],
    );
  }

  Widget _lanes(bool narrow) {
    final plan = _s.preview;
    if (_s.phase == SyncPhase.reading || plan == null) {
      if (_s.phase == SyncPhase.failed) return _log();
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: EncoreColors.amber),
            const SizedBox(height: 14),
            Text(
              context.l10n.syncReadingBoth,
              style: EncoreText.sans(size: 14, color: EncoreColors.white(0.7)),
            ),
          ],
        ),
      );
    }
    final here = plan.here.lanes;
    final there = plan.there.lanes;
    final o = _s.options;
    return ListView.separated(
      itemCount: Lane.values.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final lane = Lane.values[i];
        return LaneRow(
          lane: lane,
          on: laneOn(lane, o),
          switchable: laneSwitchable(lane, o),
          toHere: here[lane]!,
          toThere: there[lane]!,
          narrow: narrow,
          onToggle: () => _set(laneToggled(lane, _options)),
        );
      },
    );
  }

  Widget _log() => StatusLog(
    events: _s.log,
    progress: _s.progress,
    other: _other,
    failure: _s.failure,
    onlyDifferences: _options.onlyDifferences,
    onOnlyDifferences: (v) => _set(_options.copyWith(onlyDifferences: v)),
  );

  Widget _bottomBar(BuildContext context) {
    final l10n = context.l10n;
    final plan = _s.preview;
    final changes = plan?.changes ?? 0;
    final waiting = plan?.unanswered ?? 0;
    final ready = _s.phase == SyncPhase.ready;
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.end,
      children: [
        _RulePicker(
          value: _options.rule,
          mode: widget.mode,
          onChanged: (r) => _set(_options.copyWith(rule: r)),
        ),
        if (waiting > 0)
          Text(
            l10n.syncWaitingAnswers(waiting),
            style: EncoreText.sans(size: 13, color: EncoreColors.amber),
          ),
        SoftButton(
          label: l10n.syncOptionsButton,
          icon: TablerIcons.adjustments,
          height: 48,
          onTap: () => showSyncOptions(
            context,
            mode: widget.mode,
            options: _options,
            seesAllFiles: widget.seesAllFiles,
            onChanged: _set,
          ),
        ),
        AmberButton(
          label: !ready
              ? l10n.syncReadingShort
              : changes + waiting == 0
              ? l10n.syncNothingToSync
              : l10n.syncChangesButton(changes + waiting),
          icon: TablerIcons.refresh,
          height: 52,
          onTap: ready && changes + waiting > 0 ? _sync : null,
        ),
      ],
    );
  }

  Widget _endBar(BuildContext context) {
    final l10n = context.l10n;
    return switch (_s.phase) {
      SyncPhase.running => Align(
        alignment: Alignment.centerRight,
        child: SoftButton(
          label: l10n.commonCancel,
          height: 48,
          onTap: () async {
            final ok = await confirmCancelSync(context);
            if (ok) _s.cancel();
          },
        ),
      ),
      _ => Wrap(
        spacing: 12,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_s.report case final r? when _s.phase == SyncPhase.done)
            Text(
              l10n.syncDoneSummary(r.here, r.there),
              style: EncoreText.sans(size: 14, color: EncoreColors.emerald),
            ),
          AmberButton(
            label: l10n.syncAgain,
            icon: TablerIcons.refresh,
            height: 52,
            onTap: _again,
          ),
        ],
      ),
    };
  }
}

/// "When both changed": the merge rule.
class _RulePicker extends StatelessWidget {
  const _RulePicker({
    required this.value,
    required this.mode,
    required this.onChanged,
  });

  final MergeRule value;
  final SyncMode mode;
  final ValueChanged<MergeRule> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.syncWhenBothChanged, style: EncoreText.sans(size: 14)),
        const SizedBox(width: 10),
        DropdownButton<MergeRule>(
          value: value,
          dropdownColor: EncoreColors.ink,
          style: EncoreText.sans(size: 14),
          underline: const SizedBox.shrink(),
          onChanged: (r) {
            if (r != null) onChanged(r);
          },
          items: [
            for (final r in MergeRule.values)
              if (!(mode == SyncMode.backup && r == MergeRule.alwaysThis) ||
                  r == value)
                DropdownMenuItem(value: r, child: Text(l10n.ruleName(r, mode))),
          ],
        ),
      ],
    );
  }
}

/// Asks before cancelling a running sync.
Future<bool> confirmCancelSync(BuildContext context) async {
  final l10n = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text(l10n.syncCancelTitle, style: EncoreText.serif(size: 22)),
      content: Text(
        l10n.syncCancelBody,
        style: EncoreText.sans(size: 14, color: EncoreColors.white(0.7)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.syncKeepSyncing),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            l10n.syncStopSync,
            style: const TextStyle(color: EncoreColors.rose),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
