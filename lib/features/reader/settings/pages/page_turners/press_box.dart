import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/library/library.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';
import '../../double_press.dart';
import 'action_chips.dart';
import 'key_chip.dart';
import 'pedal_press.dart';
import 'pedal_setup_view.dart';
import 'press_box_controller.dart';

/// The top of the Page turners page: press a pedal (keyboard or MIDI) or a
/// key and it shows what that does, with Change (pick another action) and
/// Remove. From here the setup of a left and a right pedal starts, which
/// takes the box over ([PedalSetupView]). Without keyboard focus (e.g.
/// after a click elsewhere on desktop) it asks for a tap first.
class PressBox extends StatelessWidget {
  const PressBox({
    required this.box,
    required this.listening,
    required this.onListen,
    required this.onCancelSetup,
    required this.onUndoSetup,
    super.key,
  });

  final PressBoxController box;

  /// The page has keyboard focus, so key presses reach it.
  final bool listening;

  /// Takes the keyboard focus back. Every button does, so the next press
  /// is heard here and doesn't press the button again.
  final VoidCallback onListen;

  final VoidCallback onCancelSetup;
  final VoidCallback onUndoSetup;

  VoidCallback _then(VoidCallback action) => () {
    action();
    onListen();
  };

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    final setup = box.setup;
    return Tap(
      onTap: onListen,
      radius: 16,
      color: amber.withValues(alpha: listening ? 0.07 : 0.03),
      border: Border.all(
        color: amber.withValues(alpha: listening ? 0.5 : 0.2),
        width: 1.5,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: setup == null
            ? _finder(context.l10n)
            : PedalSetupView(
                setup: setup,
                hit: box.hit,
                listening: listening,
                onCancel: onCancelSetup,
                onUndo: onUndoSetup,
                onDone: _then(box.endSetup),
                onStartAgain: _then(box.startSetup),
                onUseAnyway: _then(box.useAnyway),
                onNextOnly: _then(box.useForNextOnly),
                result: _result(context.l10n),
                note: _note(context.l10n),
              ),
      ),
    );
  }

  Widget _finder(AppLocalizations l10n) {
    final result = _result(l10n);
    final note = _note(l10n);
    return Column(
      children: [
        AppIcon(
          TablerIcons.keyboard,
          size: 22,
          color: listening ? EncoreColors.amber : EncoreColors.textMuted,
        ),
        const SizedBox(height: 8),
        Text(
          listening
              ? l10n.settingsKeyFinderPress
              : l10n.settingsKeyFinderTapFirst,
          textAlign: TextAlign.center,
          style: EncoreText.sans(
            size: TextSize.subhead,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        BoxHint(l10n.settingsKeyFinderHint),
        if (result != null) ...[const SizedBox(height: 14), result],
        if (note != null) ...[const SizedBox(height: 12), note],
        const SizedBox(height: 14),
        Divider(height: 1, color: EncoreColors.amber.withValues(alpha: 0.2)),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            BoxHint(l10n.settingsPedalSetupAsk),
            KeyChip(
              label: l10n.settingsPedalSetup,
              amber: true,
              onTap: _then(box.startSetup),
            ),
          ],
        ),
      ],
    );
  }

  /// What the last press does; null before the first.
  Widget? _result(AppLocalizations l10n) {
    final hit = box.hit;
    if (hit == null) return null;
    final midi = hit is MidiPress ? hit : null;
    final score = midi?.opensScore;
    final action = hit.action;
    final does = score != null
        ? opensScoreLabel(l10n, score)
        : action?.label(l10n);
    final fixed = score != null || hit.locked;
    final from = midi?.device;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              KeyCap(hit.label(l10n), midi: midi != null, large: true),
              AppIcon(
                TablerIcons.arrow_right,
                size: 12,
                color: EncoreColors.textMuted,
                directional: true,
              ),
              Text(
                does ?? l10n.settingsKeyNotSet,
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w500,
                  color: does == null ? EncoreColors.textMuted : null,
                ),
              ),
              if (!fixed)
                KeyChip(
                  label: action == null
                      ? l10n.settingsKeySet
                      : l10n.settingsKeyChange,
                  amber: true,
                  onTap: _then(box.togglePicking),
                ),
              if (!fixed && action != null)
                KeyChip(label: l10n.commonRemove, onTap: _then(box.removeHit)),
            ],
          ),
        ),
        if (from != null) BoxHint(l10n.settingsMidiFrom(from)),
        if (score != null) BoxHint(l10n.settingsMidiOpensScoreHint),
        if (hit.locked)
          BoxNote(l10n.settingsMidiPressLocked, icon: TablerIcons.lock),
        if (box.picking && !fixed) ...[
          BoxHint(l10n.settingsKeyPick(hit.label(l10n))),
          ActionChips(
            selected: action,
            onPick: (a) {
              box.pick(a);
              onListen();
            },
          ),
        ],
      ],
    );
  }

  /// Two quick presses of the same pedal: ignored, or perhaps a bounce.
  Widget? _note(AppLocalizations l10n) {
    final quick = box.quick;
    if (quick == null) return null;
    final name = quick.press.label(l10n);
    final gap = NumberFormat(
      '0.00',
      l10n.localeName,
    ).format(quick.gap.inMilliseconds / 1000);
    if (quick.ignored) {
      return BoxNote(l10n.settingsDoublePressIgnored(name, gap));
    }
    // Turned on since, below the box.
    if (DoublePress.shared.milliseconds != 0) return null;
    return BoxNote(
      l10n.settingsDoublePressFound(name, gap),
      button: KeyChip(
        label: l10n.settingsDoublePressTurnOn(
          doublePressSeconds(l10n, DoublePress.suggested),
        ),
        amber: true,
        onTap: _then(box.ignoreDoubles),
      ),
    );
  }
}

/// "Opens Clair de lune", for a MIDI press that opens score [id].
String opensScoreLabel(AppLocalizations l10n, int id) =>
    l10n.settingsMidiOpensScore(Library.shared.tryById(id)?.title ?? '…');

/// [milliseconds] in seconds, as the language writes it: "0.2".
String doublePressSeconds(AppLocalizations l10n, int milliseconds) =>
    NumberFormat('0.0', l10n.localeName).format(milliseconds / 1000);

/// A quiet centered line in the [PressBox].
class BoxHint extends StatelessWidget {
  const BoxHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    ),
  );
}

/// An explanation in the [PressBox], on a ground of its own, with a
/// [button] when there's something to do about it.
class BoxNote extends StatelessWidget {
  const BoxNote(this.text, {this.icon, this.button, super.key});

  final String text;
  final IconData? icon;
  final Widget? button;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        if (icon case final i?)
          AppIcon(i, size: 15, color: EncoreColors.textSecondary),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                text,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  height: 1.45,
                  color: EncoreColors.textSecondary,
                ),
              ),
              ?button,
            ],
          ),
        ),
      ],
    ),
  );
}
