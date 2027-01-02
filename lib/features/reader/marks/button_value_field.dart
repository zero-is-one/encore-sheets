import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/pick_files.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../midi/midi_hub.dart';
import '../score_details/details_midi_parts.dart';
import 'button_files.dart';
import 'button_score.dart';
import 'button_tempo_field.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// The field for a button's setting, by what its action needs
/// ([ButtonAction.value]): a number, a pitch, a written note, a web address, a start time,
/// a file (typed or chosen), a score and page, or a list of MIDI messages.
/// Typing goes to [onChanged] (one undo step for the whole edit); other
/// changes to [onRecordedChange] (one step each).
class ButtonValueField extends StatefulWidget {
  const ButtonValueField({
    required this.button,
    required this.onChanged,
    required this.onRecordedChange,
    this.meter = 4,
    this.autofocus = false,
    super.key,
  });

  final PageButton button;
  final ValueChanged<VoidCallback> onChanged;
  final ValueChanged<VoidCallback> onRecordedChange;

  /// On top of the score's time signature, for a tempo.
  final int meter;

  /// A written note's field takes the keyboard as it opens.
  final bool autofocus;

  @override
  State<ButtonValueField> createState() => _ButtonValueFieldState();
}

class _ButtonValueFieldState extends State<ButtonValueField> {
  String _search = '';

  /// Typed as Open score's page, but no page yet (the field emptied).
  String? _pageText;
  bool _adding = false;
  bool _learning = false;

  PageButton get _b => widget.button;

  void _type(String v) => widget.onChanged(() => _b.value = v);

  @override
  void dispose() {
    if (_learning) MidiHub.shared.cancelLearn();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (_b.action.value) {
      ActionValue.none => const SizedBox.shrink(),
      ActionValue.bpm => ButtonTempoField(
        button: _b,
        meter: widget.meter,
        onChanged: widget.onChanged,
        onRecordedChange: widget.onRecordedChange,
      ),
      ActionValue.pitch => PanelField(
        value: _b.value,
        hint: l10n.marksValuePitchHint,
        onChanged: _type,
      ),
      ActionValue.text => PanelField(
        value: _b.value,
        hint: l10n.marksValueTextHint,
        multiline: true,
        autofocus: widget.autofocus,
        onChanged: _type,
      ),
      ActionValue.page => PanelField(
        value: _b.value,
        hint: l10n.marksValuePageHint,
        keyboard: TextInputType.number,
        onChanged: _type,
      ),
      ActionValue.url => PanelField(
        value: _b.value,
        hint: l10n.marksValueUrlHint,
        keyboard: TextInputType.url,
        onChanged: _type,
      ),
      ActionValue.time => PanelField(
        value: _b.value,
        hint: l10n.marksValueTimeHint,
        onChanged: _type,
      ),
      ActionValue.file => _file(l10n),
      ActionValue.score => _score(l10n),
      ActionValue.midi => _midi(l10n),
    };
  }

  Widget _file(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PanelField(
        value: _b.value,
        hint: l10n.marksValueFileHint,
        onChanged: _type,
      ),
      const SizedBox(height: 8),
      SoftButton(
        icon: TablerIcons.folder_open,
        label: l10n.marksValueChooseFile,
        height: 34,
        radius: 10,
        fontSize: 12.5,
        onTap: () => unawaited(_chooseFile()),
      ),
    ],
  );

  Future<void> _chooseFile() async {
    final f = await AppWork.during(() => pickFile(const []));
    if (f == null) return;
    final value = await ButtonFiles.valueFor(f);
    if (!mounted) return;
    widget.onRecordedChange(() => _b.value = value);
    setState(() {});
  }

  /// A score from the library (search by title) and the page to open on.
  Widget _score(AppLocalizations l10n) {
    final at = parseScoreAt(_b.value);
    final chosen = scoreNamed(at);
    final q = _search.toLowerCase();
    final matches = q.isEmpty
        ? const <Score>[]
        : Library.shared.visibleScores
              .where((s) => s.title.toLowerCase().contains(q))
              .take(6)
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          chosen?.title ?? l10n.marksValueNoScore,
          style: EncoreText.sans(
            size: TextSize.body,
            weight: FontWeight.w600,
            color: chosen == null ? EncoreColors.textMuted : Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        PanelField(
          value: _search,
          hint: l10n.marksValueFindScore,
          onChanged: (v) => setState(() => _search = v),
        ),
        for (final s in matches)
          Tap(
            onTap: () {
              widget.onRecordedChange(
                () => _b.value = formatScoreAt(s.uid, at?.page ?? 0),
              );
              setState(() => _search = '');
            },
            radius: 8,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              child: Text(
                s.title,
                style: EncoreText.sans(size: TextSize.callout),
              ),
            ),
          ),
        if (chosen != null) ...[
          const SizedBox(height: 8),
          // Left without a page: the saved one shows again.
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (on) {
              if (!on && mounted) setState(() => _pageText = null);
            },
            child: PanelField(
              value: _pageText ?? '${(at?.page ?? 0) + 1}',
              hint: l10n.marksValuePageHint,
              keyboard: TextInputType.number,
              onChanged: (v) {
                final p = int.tryParse(v) ?? 0;
                setState(() => _pageText = p < 1 ? v : null);
                if (p < 1) return;
                widget.onChanged(
                  () => _b.value = formatScoreAt(chosen.uid, p - 1),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  /// The messages in order (move up, remove), Add from the kinds, and
  /// Learn from a connected device.
  Widget _midi(AppLocalizations l10n) {
    final hub = MidiHub.shared;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    return ListenableBuilder(
      listenable: hub,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hub.connected.isEmpty) Text(l10n.marksMidiNoDevice, style: muted),
          if (_b.midi.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.detailsMidiNothingYet, style: muted),
            ),
          for (final (i, m) in _b.midi.indexed)
            Row(
              children: [
                if (i > 0)
                  RoundIconButton(
                    icon: TablerIcons.arrow_up,
                    tooltip: l10n.detailsMidiMoveUp,
                    size: 28,
                    iconSize: 11,
                    background: Colors.transparent,
                    onTap: () => widget.onRecordedChange(() {
                      _b.midi.insert(i - 1, _b.midi.removeAt(i));
                    }),
                  )
                else
                  const SizedBox(width: 28),
                const SizedBox(width: 4),
                Expanded(
                  child: MidiMessageRow(
                    message: m,
                    onRemove: () =>
                        widget.onRecordedChange(() => _b.midi.removeAt(i)),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              SoftButton(
                icon: _adding ? TablerIcons.x : TablerIcons.plus,
                label: _adding ? l10n.commonCancel : l10n.detailsMidiAddMessage,
                height: 32,
                radius: 16,
                fontSize: 12,
                horizontal: 12,
                active: _adding,
                onTap: () => setState(() => _adding = !_adding),
              ),
              SoftButton(
                icon: TablerIcons.antenna_bars_5,
                label: _learning ? l10n.commonCancel : l10n.marksMidiLearn,
                height: 32,
                radius: 16,
                fontSize: 12,
                horizontal: 12,
                active: _learning,
                onTap: () => unawaited(_learn()),
              ),
            ],
          ),
          if (_adding)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final k in MidiKind.values)
                    MidiChip(
                      label: k.label(l10n),
                      detail: MidiMessage.preset(k).hex,
                      onTap: () {
                        setState(() => _adding = false);
                        widget.onRecordedChange(
                          () => _b.midi.add(MidiMessage.preset(k)),
                        );
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The next message a connected device sends is added to the list.
  Future<void> _learn() async {
    final hub = MidiHub.shared;
    if (_learning) return hub.cancelLearn();
    setState(() => _learning = true);
    final m = await hub.learn();
    if (!mounted) return;
    setState(() => _learning = false);
    if (m != null) widget.onRecordedChange(() => _b.midi.add(m));
  }
}
