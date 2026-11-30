import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../general_settings.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Rebuilds [builder] whenever the general settings change.
class _General extends StatelessWidget {
  const _General(this.builder);

  final Widget Function(GeneralSettings g) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: GeneralSettings.shared,
    builder: (context, _) => builder(GeneralSettings.shared),
  );
}

/// Settings › General › Search: which fields the library search looks in.
class SearchSettingsPage extends StatelessWidget {
  const SearchSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => _General(
    (g) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'SEARCH IN',
          rows: [
            for (final f in SearchField.values)
              SettingsRow(
                icon: TablerIcons.search,
                label: f.label,
                toggle: g.searchIn.contains(f),
                onToggle: () => g.update(
                  () => g.searchIn.contains(f) && g.searchIn.length > 1
                      ? g.searchIn.remove(f)
                      : g.searchIn.add(f),
                ),
              ),
          ],
        ),
        const SettingsNote(
          'The Scores search matches any of these fields. At least one '
          'stays on.',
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
    (g) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'READER BACKGROUND',
          rows: [
            for (final (i, s) in EncoreColors.stages.indexed)
              SettingsRow(
                icon: g.stage == i
                    ? TablerIcons.circle_check
                    : TablerIcons.circle,
                label: s.name,
                value: g.stage == i ? 'On' : null,
                onTap: () => g.update(() => g.stage = i),
              ),
          ],
        ),
        const SettingsNote(
          'Black suits OLED screens and dark stages; Warm and Slate are '
          'gentler on the eyes than Graphite in a dim room.',
        ),
      ],
    ),
  );
}

/// Settings › More › Accessibility: larger text, less motion.
class AccessibilityPage extends StatelessWidget {
  const AccessibilityPage({super.key});

  @override
  Widget build(BuildContext context) => _General(
    (g) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'READING',
          rows: [
            SettingsRow(
              icon: TablerIcons.text_size,
              label: 'Larger text and controls',
              toggle: g.largeText,
              onToggle: () => g.update(() => g.largeText = !g.largeText),
            ),
            SettingsRow(
              icon: TablerIcons.player_pause,
              label: 'Reduce motion',
              toggle: g.reduceMotion,
              onToggle: () => g.update(() => g.reduceMotion = !g.reduceMotion),
            ),
          ],
        ),
        const SettingsNote(
          'Larger text scales the whole interface by 15%. Reduce motion '
          'turns pages without animation.',
        ),
      ],
    ),
  );
}

/// Settings › General › MIDI and More › App icon: what's needed before
/// they can work (see reference/functional-notes.md).
class NotAvailablePage extends StatelessWidget {
  const NotAvailablePage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [SettingsNote(message)],
  );
}

/// Settings › More › App icon.
class AppIconPage extends StatelessWidget {
  const AppIconPage({super.key});

  @override
  Widget build(BuildContext context) => const NotAvailablePage(
    'Alternative app icons need extra launcher entries in the Android and '
    'iOS projects, which this build doesn\'t include yet. The app keeps '
    'its standard icon.',
  );
}
