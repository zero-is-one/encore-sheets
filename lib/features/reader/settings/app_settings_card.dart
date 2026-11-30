import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/reader_dialogs.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

/// App settings (Settings in the Tools menu): a sidebar of categories
/// (General, Page turning, Display, Library, Annotation, More) beside the
/// chosen one's rows. UI only for now: switches and pickers change on
/// screen but nothing is applied or saved, except Gestures and Controls,
/// which open the working reader settings ([onReaderSettings]).
class AppSettingsCard extends StatefulWidget {
  const AppSettingsCard({
    required this.onClose,
    required this.onReaderSettings,
    super.key,
  });

  final VoidCallback onClose;
  final VoidCallback onReaderSettings;

  @override
  State<AppSettingsCard> createState() => _AppSettingsCardState();
}

class _AppSettingsCardState extends State<AppSettingsCard> {
  final _on = <String>{'Up next', 'Show status bar'};

  /// Picker rows: their options, and the chosen one's index.
  static const _choices = {
    'Page transitions': ['Off', 'Slide', 'Fade', 'Curl'],
    'Flip between scores': ['Setlists', 'Library', 'Off'],
    'Page advance': ['Visible pages', 'Single page', 'Half page'],
    'Variable width': ['Low', 'Medium', 'High', 'Off'],
  };
  final _chosen = <String, int>{};

  Widget _toggle(IconData icon, String label) => SettingsRow(
    icon: icon,
    label: label,
    toggle: _on.contains(label),
    onToggle: () => setState(
      () => _on.contains(label) ? _on.remove(label) : _on.add(label),
    ),
  );

  Widget _choice(IconData icon, String label) {
    final options = _choices[label]!;
    final i = _chosen[label] ?? 0;
    return SettingsRow(
      icon: icon,
      label: label,
      value: options[i],
      onCycle: () => setState(() => _chosen[label] = (i + 1) % options.length),
    );
  }

  Widget _page(
    IconData icon,
    String label, {
    String? value,
    VoidCallback? onTap,
  }) => SettingsRow(
    icon: icon,
    label: label,
    value: value,
    opens: true,
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final reader = widget.onReaderSettings;
    return ReaderDialog(
      eyebrow: 'ENCORE SHEETS',
      title: 'Settings',
      width: 640,
      onClose: widget.onClose,
      children: [
        SettingsSplitView(
          sections: [
            (
              icon: TablerIcons.adjustments,
              title: 'General',
              rows: [
                _toggle(TablerIcons.lock, 'Auto-lock'),
                _page(TablerIcons.search, 'Search'),
                _page(TablerIcons.devices, 'Devices'),
                _page(TablerIcons.plug_connected, 'MIDI'),
              ],
            ),
            (
              icon: TablerIcons.arrows_left_right,
              title: 'Page turning',
              rows: [
                _toggle(TablerIcons.binoculars, 'Up next'),
                _page(TablerIcons.hand_finger, 'Gestures', onTap: reader),
                _page(TablerIcons.command, 'Page turners and shortcuts'),
                _choice(TablerIcons.files, 'Page transitions'),
                _choice(TablerIcons.list_details, 'Flip between scores'),
                _choice(TablerIcons.columns_2, 'Page advance'),
              ],
            ),
            (
              icon: TablerIcons.palette,
              title: 'Display',
              rows: [
                _toggle(TablerIcons.app_window, 'Show status bar'),
                _page(TablerIcons.device_desktop, 'Controls', onTap: reader),
                _page(TablerIcons.palette, 'Theme'),
              ],
            ),
            (
              icon: TablerIcons.tags,
              title: 'Library',
              rows: [
                _toggle(TablerIcons.device_speaker, 'Use external audio'),
                _page(TablerIcons.sort_ascending, 'Sorting'),
                _page(TablerIcons.file_text, 'PDF annotations', value: 'On'),
              ],
            ),
            (
              icon: TablerIcons.brush,
              title: 'Annotation',
              rows: [
                _toggle(TablerIcons.zoom, 'Exit two-up mode'),
                _page(TablerIcons.ballpen, 'Stylus'),
                _page(TablerIcons.tools, 'Annotation tools'),
                _choice(TablerIcons.signature, 'Variable width'),
              ],
            ),
            (
              icon: TablerIcons.dots,
              title: 'More',
              rows: [
                _page(TablerIcons.accessible, 'Accessibility'),
                _page(TablerIcons.square, 'App icon'),
                _page(TablerIcons.adjustments_cog, 'Advanced options'),
                _page(TablerIcons.shield_lock, 'Restrictions', value: 'Off'),
                SettingsRow(
                  icon: TablerIcons.circle_x,
                  label: 'Reset',
                  action: 'Reset…',
                  onTap: () {},
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
