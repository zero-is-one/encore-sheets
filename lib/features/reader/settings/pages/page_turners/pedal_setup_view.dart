import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';
import '../../app_prefs.dart';
import 'key_chip.dart';
import 'pedal_press.dart';
import 'press_box.dart';
import 'press_box_controller.dart';

/// Setting up a left and a right pedal, in the [PressBox]: press one, then
/// the other, then try them. Any pedal beyond those two shows what it does
/// ([result]), to change it there.
class PedalSetupView extends StatelessWidget {
  const PedalSetupView({
    required this.setup,
    required this.hit,
    required this.listening,
    required this.onCancel,
    required this.onUndo,
    required this.onDone,
    required this.onStartAgain,
    required this.onUseAnyway,
    required this.onNextOnly,
    this.result,
    this.note,
    super.key,
  });

  final PedalSetup setup;

  /// The last press while trying the pedals.
  final PedalPress? hit;

  /// Key presses reach the page.
  final bool listening;

  final VoidCallback onCancel;
  final VoidCallback onUndo;
  final VoidCallback onDone;
  final VoidCallback onStartAgain;
  final VoidCallback onUseAnyway;
  final VoidCallback onNextOnly;

  /// What [hit] does, with Change and Remove.
  final Widget? result;

  /// About two quick presses.
  final Widget? note;

  bool get _done => setup.step == PedalStep.done;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, hint) = _words(l10n);
    final extra =
        _done && hit != null && hit != setup.left && hit != setup.right;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            spacing: 4,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.title,
                  weight: FontWeight.w600,
                ),
              ),
              BoxHint(listening ? hint : l10n.settingsKeyFinderTapFirst),
            ],
          ),
        ),
        _pedals(l10n),
        ?_help(l10n),
        if (extra) ...[
          Divider(height: 1, color: EncoreColors.amber.withValues(alpha: 0.2)),
          BoxHint(l10n.settingsPedalSetupAnother),
          ?result,
        ],
        ?note,
        if (_done && !extra) BoxHint(l10n.settingsPedalSetupMore),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: _buttons(l10n),
        ),
      ],
    );
  }

  /// The title and the line under it.
  (String, String) _words(AppLocalizations l10n) {
    final action = setup.step.action?.label(l10n) ?? '';
    final asking = setup.asking;
    if (asking != null) {
      final score = asking is MidiPress ? asking.opensScore : null;
      return (
        l10n.settingsPedalSetupInUse(asking.label(l10n)),
        score != null
            ? '${opensScoreLabel(l10n, score)}. '
                  '${l10n.settingsMidiOpensScoreHint}'
            : l10n.settingsPedalSetupInUseHint(
                asking.action?.label(l10n) ?? '',
                action,
              ),
      );
    }
    if (setup.problem == PedalProblem.same) {
      return (
        l10n.settingsPedalSetupAgain(setup.left?.label(l10n) ?? ''),
        l10n.settingsPedalSetupAgainHint,
      );
    }
    return switch (setup.step) {
      PedalStep.left => (
        l10n.settingsPedalSetupLeft,
        l10n.settingsPedalSetupBecomes(action),
      ),
      PedalStep.right => (
        l10n.settingsPedalSetupRight,
        l10n.settingsPedalSetupBecomes(action),
      ),
      PedalStep.done when setup.undo == null => (
        l10n.settingsPedalSetupWorks,
        l10n.settingsPedalSetupWorksHint,
      ),
      PedalStep.done => (
        l10n.settingsPedalSetupDone,
        l10n.settingsPedalSetupDoneHint,
      ),
    };
  }

  Widget? _help(AppLocalizations l10n) => switch (setup.problem) {
    PedalProblem.quiet => BoxNote(
      [
        l10n.settingsPedalSetupQuiet,
        l10n.settingsPedalSetupAsleep,
        l10n.settingsPedalSetupNotPaired,
        l10n.settingsPedalSetupWrongMode,
      ].join('\n'),
    ),
    PedalProblem.same => BoxNote(l10n.settingsPedalSetupSame),
    PedalProblem.locked => BoxNote(
      l10n.settingsPedalSetupMidiLocked,
      icon: TablerIcons.lock,
    ),
    PedalProblem.inUse || PedalProblem.opensScore || null => null,
  };

  List<Widget> _buttons(AppLocalizations l10n) {
    Widget main(String label, VoidCallback onTap) =>
        AmberButton(label: label, height: 44, radius: 12, onTap: onTap);
    Widget other(String label, VoidCallback onTap) =>
        SoftButton(label: label, height: 44, radius: 12, onTap: onTap);
    if (_done) {
      return [
        main(l10n.commonDone, onDone),
        if (setup.undo != null) other(l10n.commonUndo, onUndo),
      ];
    }
    return [
      if (setup.problem == PedalProblem.inUse)
        main(
          l10n.settingsPedalSetupUse(setup.step.action?.label(l10n) ?? ''),
          onUseAnyway,
        ),
      if (setup.problem == PedalProblem.same) ...[
        main(l10n.settingsPedalSetupStartAgain, onStartAgain),
        other(
          l10n.settingsPedalSetupOnly(ReaderAction.next.label(l10n)),
          onNextOnly,
        ),
      ],
      other(l10n.commonCancel, onCancel),
    ];
  }

  /// The two pedals, each with its key once heard; done, the small page
  /// they turn.
  Widget _pedals(AppLocalizations l10n) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 10,
    children: [
      Flexible(
        child: _Pedal(
          press: setup.left,
          action: ReaderAction.previous,
          empty: _done
              ? l10n.settingsPedalSetupNotUsed
              : l10n.settingsPedalSetupLeftSide,
          waiting: _waiting(PedalStep.left),
          lit: _lit(setup.left),
        ),
      ),
      Flexible(
        child: _Pedal(
          press: setup.right,
          action: ReaderAction.next,
          empty: l10n.settingsPedalSetupRightSide,
          waiting: _waiting(PedalStep.right),
          lit: _lit(setup.right),
        ),
      ),
      if (_done) _TryPage(setup.tryPage),
    ],
  );

  bool _waiting(PedalStep step) => setup.step == step && setup.asking == null;

  bool _lit(PedalPress? press) => _done && press != null && press == hit;
}

class _Pedal extends StatelessWidget {
  const _Pedal({
    required this.press,
    required this.action,
    required this.empty,
    required this.waiting,
    required this.lit,
  });

  /// What it sends, once heard.
  final PedalPress? press;

  /// What it does, once heard.
  final ReaderAction action;

  /// Shown until then.
  final String empty;

  /// It's the one to press now.
  final bool waiting;

  /// It was just pressed, to try it.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const amber = EncoreColors.amber;
    final on = waiting || lit;
    final text = EncoreText.sans(
      size: TextSize.footnote,
      color: waiting ? amber : EncoreColors.textTertiary,
    );
    return Container(
      width: 112,
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: on ? amber.withValues(alpha: 0.18) : EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? amber : EncoreColors.border, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 5,
        children: [
          if (press case final p?) ...[
            KeyCap(p.label(l10n), midi: p is MidiPress),
            Text(action.label(l10n), textAlign: TextAlign.center, style: text),
          ] else
            Text(
              waiting ? l10n.settingsPedalSetupPressNow : empty,
              textAlign: TextAlign.center,
              style: text,
            ),
        ],
      ),
    );
  }
}

/// A small sheet of music with its page number.
class _TryPage extends StatelessWidget {
  const _TryPage(this.page);

  final int page;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.settingsPedalSetupTryPage(page),
    liveRegion: true,
    child: ExcludeSemantics(
      child: Container(
        width: 54,
        height: 72,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 3),
        decoration: BoxDecoration(
          color: EncoreColors.paperWhite,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          children: [
            for (var i = 0; i < 5; i++)
              Container(
                height: 1,
                margin: const EdgeInsets.only(bottom: 6),
                color: EncoreColors.ink.withValues(alpha: 0.4),
              ),
            const Spacer(),
            Text(
              '$page',
              textScaler: TextScaler.noScaling,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: EncoreColors.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
