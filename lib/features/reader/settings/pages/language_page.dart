import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/phone.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../browse/popover_controls.dart';
import '../app_prefs.dart';

/// The app language the device's languages pick (English if the app has
/// none of them).
AppLanguage deviceAppLanguage() {
  final locale = resolveAppLocale(
    WidgetsBinding.instance.platformDispatcher.locales,
    AppLocalizations.supportedLocales,
  );
  return languageForLocale(locale) ?? languageForLocale(const Locale('en'))!;
}

/// The Language row's value: "Device (English)" or the chosen language,
/// each in its own name.
String languageLabel(BuildContext context, String language) {
  final chosen = localeForLanguage(language);
  if (chosen == null) {
    return context.l10n.languageDeviceValue(deviceAppLanguage().native);
  }
  return languageForLocale(chosen)!.native;
}

/// Settings › General › Language: follow the device, or pick one of
/// [appLanguages] from a searchable list. The app switches as soon as one
/// is picked (`EncoreApp` listens to [appLanguage]).
class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  String _query = '';

  /// The list scrolls on its own under the search field, so the card keeps
  /// its size, back row and search field while you scroll or type. On a
  /// phone the whole page scrolls instead.
  late final ScrollController _scroll;

  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Open with the chosen language in view, two rows showing above it.
    final chosen = localeForLanguage(appLanguage.value) == null
        ? 0
        : 1 + appLanguages.indexWhere((l) => l.english == appLanguage.value);
    _scroll = ScrollController(
      initialScrollOffset: ((chosen - 2) * _Option.height)
          .clamp(0, double.infinity)
          .toDouble(),
    );
    if (chosen < 3) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _chosen.currentContext;
      if (row == null || !PhoneScreen.either(row)) return;
      Scrollable.ensureVisible(row, alignment: 0.3).ignore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Six rows tall, fewer on a short screen. Fixed, so filtering doesn't
  /// resize the card.
  double _listHeight(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * 0.4)
          .clamp(_Option.height * 3, _Option.height * 6)
          .toDouble();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final q = _query.toLowerCase();
    final matches = [
      for (final l in appLanguages)
        if ('${l.native} ${l.english}'.toLowerCase().contains(q)) l,
    ];
    return ValueListenableBuilder(
      valueListenable: appLanguage,
      builder: (context, current, _) {
        final options = [
          if (q.isEmpty)
            _Option(
              title: l10n.languageDevice,
              subtitle: deviceAppLanguage().native,
              selected: localeForLanguage(current) == null,
              onTap: () => appLanguage.value = deviceLanguage,
            ),
          // Each in its own name, with the English name to search by.
          for (final l in matches)
            _Option(
              key: current == l.english ? _chosen : null,
              title: l.native,
              subtitle: l.native == l.english ? null : l.english,
              selected: current == l.english,
              onTap: () => appLanguage.value = l.english,
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            PopoverSearchField(
              hint: l10n.languageSearchHint,
              onSearch: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            if (PhoneScreen.either(context))
              ...options
            else
              SizedBox(
                height: _listHeight(context),
                child: Scrollbar(
                  controller: _scroll,
                  child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.zero,
                    itemExtent: _Option.height,
                    children: options,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  static const height = 48.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(title, style: EncoreText.sans(size: TextSize.body)),
              ),
              if (subtitle case final s?)
                Text(
                  s,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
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
