import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'settings_rows.dart';

/// One settings category: its sidebar icon and name, and its rows.
typedef SettingsSection = ({IconData icon, String title, List<Widget> rows});

/// Settings categories in a sidebar, with the chosen one's rows beside it.
/// Below [_splitWidth] the sidebar becomes a list you tap into, with a
/// back row to return to it.
class SettingsSplitView extends StatefulWidget {
  const SettingsSplitView({required this.sections, super.key});

  final List<SettingsSection> sections;

  @override
  State<SettingsSplitView> createState() => _SettingsSplitViewState();
}

const _splitWidth = 480.0;

class _SettingsSplitViewState extends State<SettingsSplitView> {
  var _selected = 0;

  /// Narrow layout only: whether a category is open instead of the list.
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final sections = widget.sections;
    final section = sections[_selected];
    final detail = SettingsGroup(
      title: section.title.toUpperCase(),
      rows: section.rows,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _splitWidth) {
          if (_open) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                SettingsNavItem(
                  icon: TablerIcons.chevron_left,
                  label: 'All settings',
                  onTap: () => setState(() => _open = false),
                ),
                detail,
              ],
            );
          }
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              children: [
                for (final (i, s) in sections.indexed)
                  SettingsNavItem(
                    icon: s.icon,
                    label: s.title,
                    opens: true,
                    onTap: () => setState(() {
                      _selected = i;
                      _open = true;
                    }),
                  ),
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 168,
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Column(
                  spacing: 2,
                  children: [
                    for (final (i, s) in sections.indexed)
                      SettingsNavItem(
                        icon: s.icon,
                        label: s.title,
                        selected: i == _selected,
                        onTap: () => setState(() => _selected = i),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              // Tall enough for the longest category, so switching
              // categories doesn't resize the dialog.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 330),
                child: detail,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A sidebar category, amber when [selected]; with [opens], a chevron.
class SettingsNavItem extends StatelessWidget {
  const SettingsNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.opens = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final color = selected ? EncoreColors.amber : EncoreColors.white(0.8);
    return SizedBox(
      height: 42,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              SizedBox(width: 20, child: AppIcon(icon, size: 15, color: color)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 14, color: color),
                ),
              ),
              if (opens)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 11,
                  color: EncoreColors.white(0.3),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
