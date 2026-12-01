import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../midi/midi_hub.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';

/// Settings › Page turning › Page turners and shortcuts: connected devices,
/// then every reader action with its keys. Bind… waits for the next key or
/// pedal press (pedals send keys) and binds it; Escape cancels. Tapping a
/// key chip removes it.
class PageTurnersPage extends StatefulWidget {
  const PageTurnersPage({this.onMidi, super.key});

  /// Opens Settings › MIDI.
  final VoidCallback? onMidi;

  @override
  State<PageTurnersPage> createState() => _PageTurnersPageState();
}

class _PageTurnersPageState extends State<PageTurnersPage> {
  final _bindings = InputBindings.shared;
  final _focus = FocusNode();

  /// The action waiting for a key press.
  ReaderAction? _capturing;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _capture(ReaderAction a) {
    setState(() => _capturing = a);
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    final action = _capturing;
    if (action == null || e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey != LogicalKeyboardKey.escape) {
      _bindings.bind(action, e.logicalKey);
    }
    setState(() => _capturing = null);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([_bindings, MidiHub.shared]),
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsGroup(
              title: l10n.settingsGroupDevices,
              rows: [
                SettingsRow(
                  icon: TablerIcons.bluetooth,
                  label: l10n.settingsKeyboardPedals,
                  value: l10n.settingsPairInBluetooth,
                ),
                SettingsRow(
                  icon: TablerIcons.plug_connected,
                  label: l10n.settingsMidiDevices,
                  value: switch (MidiHub.shared.connected.length) {
                    0 => l10n.settingsMidiNoneConnected,
                    1 => MidiHub.shared.connected.first.name,
                    final n => l10n.settingsMidiConnectedCount(n),
                  },
                  opens: widget.onMidi != null,
                  onTap: widget.onMidi,
                ),
              ],
            ),
            SettingsGroup(
              title: l10n.settingsGroupActions,
              rows: [for (final a in ReaderAction.values) _actionRow(a)],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(
                l10n.settingsBindNote,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionRow(ReaderAction a) {
    final waiting = _capturing == a;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SizedBox(
              width: 130,
              child: Text(
                a.label(context.l10n),
                style: EncoreText.sans(size: 14),
              ),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                for (final k in _bindings.keys[a]!)
                  _KeyChip(
                    label: keyName(k),
                    onTap: () => _bindings.unbind(a, k),
                  ),
                _KeyChip(
                  label: waiting
                      ? context.l10n.settingsBindWaiting
                      : context.l10n.settingsBind,
                  amber: true,
                  onTap: () =>
                      waiting ? setState(() => _capturing = null) : _capture(a),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyChip extends StatelessWidget {
  const _KeyChip({
    required this.label,
    required this.onTap,
    this.amber = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool amber;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: amber
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : EncoreColors.white(0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: amber ? EncoreColors.amber : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
