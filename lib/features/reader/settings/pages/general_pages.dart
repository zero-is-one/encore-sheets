import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../search/recent_searches.dart';
import '../general_settings.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Rebuilds [builder] whenever the general settings change.
class _General extends StatelessWidget {
  const _General(this.builder);

  final Widget Function(GeneralSettings g, AppLocalizations l10n) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: GeneralSettings.shared,
    builder: (context, _) => builder(GeneralSettings.shared, context.l10n),
  );
}

/// Settings › General › Search: which fields the library search looks in,
/// and clearing what the search popover remembers.
class SearchSettingsPage extends StatelessWidget {
  const SearchSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => _General(
    (g, l10n) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.settingsGroupSearchIn,
          rows: [
            for (final f in SearchField.values)
              SettingsRow(
                icon: TablerIcons.search,
                label: f.label(l10n),
                toggle: g.searchIn.contains(f),
                onToggle: () => g.update(
                  () => g.searchIn.contains(f) && g.searchIn.length > 1
                      ? g.searchIn.remove(f)
                      : g.searchIn.add(f),
                ),
              ),
          ],
        ),
        SettingsNote(l10n.settingsSearchNote),
        ListenableBuilder(
          listenable: RecentSearches.shared,
          builder: (context, _) {
            final empty = RecentSearches.shared.isEmpty;
            return SettingsGroup(
              title: l10n.settingsGroupSearchHistory,
              rows: [
                SettingsRow(
                  icon: TablerIcons.history,
                  label: l10n.settingsClearSearchHistory,
                  value: empty ? l10n.settingsSearchHistoryEmpty : null,
                  action: empty ? null : l10n.commonClear,
                  onTap: empty ? null : RecentSearches.shared.clear,
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

/// Settings › Display › Theme: the colour around the pages.
class ThemePage extends StatelessWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext context) => _General(
    (g, l10n) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.settingsGroupReaderBackground,
          rows: [
            for (final (i, _) in EncoreColors.stages.indexed)
              SettingsRow(
                icon: g.stage == i
                    ? TablerIcons.circle_check
                    : TablerIcons.circle,
                label: stageName(l10n, i),
                value: g.stage == i ? l10n.commonOn : null,
                onTap: () => g.update(() => g.stage = i),
              ),
          ],
        ),
        SettingsNote(l10n.settingsThemeNote),
      ],
    ),
  );
}

/// Settings › More › Accessibility: larger text, less motion.
class AccessibilityPage extends StatelessWidget {
  const AccessibilityPage({super.key});

  @override
  Widget build(BuildContext context) => _General(
    (g, l10n) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.settingsGroupReading,
          rows: [
            SettingsRow(
              icon: TablerIcons.text_size,
              label: l10n.settingsLargerText,
              toggle: g.largeText,
              onToggle: () => g.update(() => g.largeText = !g.largeText),
            ),
            SettingsRow(
              icon: TablerIcons.contrast,
              label: l10n.settingsHigherContrast,
              toggle: g.highContrast,
              onToggle: () => g.update(() => g.highContrast = !g.highContrast),
            ),
            SettingsRow(
              icon: TablerIcons.player_pause,
              label: l10n.settingsReduceMotion,
              toggle: g.reduceMotion,
              onToggle: () => g.update(() => g.reduceMotion = !g.reduceMotion),
            ),
          ],
        ),
        SettingsNote(l10n.settingsAccessibilityNote),
      ],
    ),
  );
}

/// Settings › General › MIDI: what's needed before
/// it can work (see reference/functional-notes.md).
class NotAvailablePage extends StatelessWidget {
  const NotAvailablePage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [SettingsNote(message)],
  );
}
