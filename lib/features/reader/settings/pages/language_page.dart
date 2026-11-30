import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../browse/popover_controls.dart';
import '../app_prefs.dart';

/// App languages, each in its own name, then English.
const appLanguages = <(String, String)>[
  ('العربية', 'Arabic'),
  ('Català', 'Catalan'),
  ('中文', 'Chinese'),
  ('Čeština', 'Czech'),
  ('Dansk', 'Danish'),
  ('Nederlands', 'Dutch'),
  ('English', 'English'),
  ('Suomi', 'Finnish'),
  ('Français', 'French'),
  ('Deutsch', 'German'),
  ('Ελληνικά', 'Greek'),
  ('עברית', 'Hebrew'),
  ('Magyar', 'Hungarian'),
  ('Italiano', 'Italian'),
  ('日本語', 'Japanese'),
  ('한국어', 'Korean'),
  ('Norsk', 'Norwegian'),
  ('Polski', 'Polish'),
  ('Português', 'Portuguese'),
  ('Română', 'Romanian'),
  ('Русский', 'Russian'),
  ('Español', 'Spanish'),
  ('Svenska', 'Swedish'),
  ('Türkçe', 'Turkish'),
  ('Українська', 'Ukrainian'),
];

/// The Language row's value: "Device (English)" or the chosen language.
String languageLabel(String language) =>
    language == 'Device' ? 'Device (English)' : language;

/// Settings › General › Language: follow the device, or pick one of
/// [appLanguages] from a searchable list. UI only: the app stays in
/// English.
class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final matches = [
      for (final l in appLanguages)
        if ('${l.$1} ${l.$2}'.toLowerCase().contains(q)) l,
    ];
    return ValueListenableBuilder(
      valueListenable: appLanguage,
      builder: (context, current, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          PopoverSearchField(
            hint: 'Search languages',
            onSearch: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          if (q.isEmpty)
            _Option(
              title: 'Device language',
              subtitle: 'English',
              selected: current == 'Device',
              onTap: () => appLanguage.value = 'Device',
            ),
          for (final (native, english) in matches)
            _Option(
              title: native,
              subtitle: native == english ? null : english,
              selected: current == english,
              onTap: () => appLanguage.value = english,
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: Text(title, style: EncoreText.sans(size: 14))),
              if (subtitle case final s?)
                Text(
                  s,
                  style: EncoreText.sans(
                    size: 12.5,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              const SizedBox(width: 10),
              SizedBox(
                width: 16,
                child: selected
                    ? const AppIcon(
                        TablerIcons.check,
                        size: 14,
                        color: EncoreColors.amber,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
