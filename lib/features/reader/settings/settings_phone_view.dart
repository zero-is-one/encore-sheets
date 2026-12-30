import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'settings_rows.dart';
import 'settings_split_view.dart';

/// Settings filling a phone's screen, under one header row: back (where
/// there's a level to go back to), the name of what's open, close. Upright
/// it's the list of categories, or the open one in its place; sideways the
/// categories stay on the left. Each side scrolls on its own under its
/// header, and nothing else does.
class SettingsPhoneView extends StatelessWidget {
  const SettingsPhoneView({
    required this.sections,
    required this.selected,
    required this.open,
    required this.paneKey,
    required this.onSelect,
    required this.onList,
    required this.onClosePage,
    required this.onClose,
    this.page,
    this.backLabel,
    super.key,
  });

  final List<SettingsSection> sections;
  final int selected;

  /// Upright: [selected] is open, rather than the list.
  final bool open;

  /// Keeps the open page as it is when the phone is turned.
  final GlobalKey paneKey;
  final ValueChanged<int> onSelect;

  /// Upright: back to the list.
  final VoidCallback onList;
  final VoidCallback onClosePage;
  final VoidCallback onClose;
  final SettingsPage? page;

  /// Where back goes from [page], when that's another page.
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final section = sections[selected];
    final upright = PhoneScreen.upright(context);
    final list = upright && !open && page == null;
    final name = page?.title ?? section.title;
    final back = page != null
        ? (label: backLabel ?? section.title, onTap: onClosePage)
        : upright && open
        ? (label: l10n.settingsAllSettings, onTap: onList)
        : null;
    final safe = MediaQuery.paddingOf(context);
    final end = 24 + safe.bottom;
    final pane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          name: list ? l10n.settingsTitle : name,
          back: back,
          onClose: onClose,
        ),
        Expanded(
          child: list
              ? _categories(EdgeInsets.fromLTRB(8, 0, 8, end), opens: true)
              : KeyedSubtree(
                  key: paneKey,
                  child: SingleChildScrollView(
                    // From the top for each category and page.
                    key: ValueKey((selected, page?.body)),
                    primary: false,
                    padding: EdgeInsets.fromLTRB(16, 0, 16, end),
                    child:
                        page?.body ??
                        section.body ??
                        SettingsGroup(note: section.note, rows: section.rows),
                  ),
                ),
        ),
      ],
    );
    return ColoredBox(
      color: EncoreColors.night,
      child: SafeArea(
        bottom: false,
        child: upright
            ? pane
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 206,
                    decoration: BoxDecoration(
                      border: BorderDirectional(
                        end: BorderSide(color: EncoreColors.divider),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: _Header.height,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _title(l10n.settingsTitle),
                            ),
                          ),
                        ),
                        Expanded(
                          child: _categories(EdgeInsets.fromLTRB(8, 0, 8, end)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: pane),
                ],
              ),
      ),
    );
  }

  Widget _categories(EdgeInsets padding, {bool opens = false}) =>
      SingleChildScrollView(
        primary: false,
        padding: padding,
        child: Column(
          children: [
            for (final (i, s) in sections.indexed)
              SettingsNavItem(
                icon: s.icon,
                label: s.title,
                opens: opens,
                selected: !opens && i == selected,
                onTap: () => onSelect(i),
              ),
          ],
        ),
      );
}

Widget _title(String text) => Text(
  text,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: EncoreText.serif(size: TextSize.title),
);

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.back,
    required this.onClose,
  });

  static const height = 52.0;

  final String name;

  /// What the back arrow goes to; null leaves it out.
  final ({String label, VoidCallback onTap})? back;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: EdgeInsetsDirectional.only(start: back == null ? 20 : 6, end: 6),
      child: Row(
        children: [
          if (back case final b?) ...[
            _button(TablerIcons.chevron_left, b.label, b.onTap),
            const SizedBox(width: 4),
          ],
          Expanded(child: Semantics(header: true, child: _title(name))),
          const SizedBox(width: 4),
          _button(TablerIcons.x, context.l10n.commonClose, onClose),
        ],
      ),
    ),
  );

  Widget _button(IconData icon, String tooltip, VoidCallback onTap) =>
      SizedBox.square(
        dimension: 44,
        child: Tap(
          onTap: onTap,
          tooltip: tooltip,
          radius: 22,
          child: Center(
            child: AppIcon(
              icon,
              size: 18,
              color: EncoreColors.textPrimary,
              directional: icon == TablerIcons.chevron_left,
            ),
          ),
        ),
      );
}
