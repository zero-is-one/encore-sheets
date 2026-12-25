import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../display_modes.dart';
import '../../widgets/display_options_body.dart';
import '../settings_rows.dart';
import 'display_modes_page.dart';
import 'settings_controls.dart';

/// Settings › Display › Display modes › a mode: its name and When (for a
/// mode of the user's own), its view, fit and turns, and Delete. A
/// built-in mode (Portrait, Landscape, Big screen) keeps its name and
/// When. [onDeleted] returns to the list, also when another window deleted
/// it.
class DisplayModePage extends StatefulWidget {
  const DisplayModePage({
    required this.mode,
    required this.onDeleted,
    super.key,
  });

  final DisplayMode mode;
  final VoidCallback onDeleted;

  @override
  State<DisplayModePage> createState() => _DisplayModePageState();
}

class _DisplayModePageState extends State<DisplayModePage> {
  late final _name = TextEditingController(text: widget.mode.name);

  /// The name it opened with: kept when the field is left empty.
  late String _before;

  /// The Whens a mode of the user's own can have.
  static const _whens = [
    ModeWhen.manual,
    ModeWhen.setlist,
    ModeWhen.portrait,
    ModeWhen.landscape,
    ModeWhen.bigScreen,
  ];

  /// The mode as it is now: a change in another window makes new ones.
  DisplayMode get _mode => DisplayModes.byUid(widget.mode.uid) ?? widget.mode;

  @override
  void initState() {
    super.initState();
    _before = _mode.name;
    DisplayModes.changed.addListener(_changed);
  }

  void _changed() {
    if (DisplayModes.byUid(widget.mode.uid) == null) {
      DisplayModes.changed.removeListener(_changed);
      return widget.onDeleted();
    }
    // Renamed elsewhere, not by what's being typed here.
    final typed = _name.text.trim();
    if (typed.isNotEmpty && typed != _mode.name) {
      _name.text = _before = _mode.name;
    }
    setState(() {});
  }

  @override
  void dispose() {
    DisplayModes.changed.removeListener(_changed);
    _name.dispose();
    super.dispose();
  }

  void _edited(VoidCallback change) {
    // Whatever the reader changed on the card goes to its mode first.
    DisplayModes.settle();
    setState(change);
    displayModesEdited();
  }

  void _delete() {
    DisplayModes.remove(_mode);
    // This closes the page ([_changed]).
    displayModesEdited();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = _mode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (m.builtIn)
          SettingsNote(l10n.displayModeBuiltInNote(m.when.label(l10n)))
        else ...[
          SettingsBlock(
            title: l10n.settingsGroupName,
            child: TextField(
              controller: _name,
              style: EncoreText.sans(size: TextSize.body),
              onChanged: (v) {
                final name = v.trim();
                _edited(() => _mode.name = name.isEmpty ? _before : name);
              },
            ),
          ),
          SettingsBlock(
            title: l10n.displayModeWhen,
            child: ChoiceChips<ModeWhen>(
              options: [
                for (final w in _whens)
                  // One set on a computer still shows on a tablet.
                  if (w.available || w == m.when) w,
              ],
              selected: m.when,
              label: (w) => w.label(l10n),
              onSelect: (w) => _edited(() => _mode.when = w),
            ),
          ),
        ],
        const SizedBox(height: 20),
        DisplayOptionsBody(
          options: m.options,
          runsOn: m.options.continuous,
          onChanged: () => _edited(() {}),
        ),
        if (!m.builtIn) ...[
          const SizedBox(height: 20),
          SettingsGroup(
            title: l10n.displayModeDeleteGroup,
            rows: [
              SettingsRow(
                icon: TablerIcons.trash,
                label: l10n.displayModeDelete,
                action: l10n.commonDelete,
                onTap: _delete,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
