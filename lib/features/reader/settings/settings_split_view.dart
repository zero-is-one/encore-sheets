import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'settings_phone_view.dart';
import 'settings_rows.dart';

/// One settings category: its sidebar icon and name, its rows, and an
/// optional [note] shown under its title. A category with a [body] (e.g.
/// Restrictions) shows that page under its title in place of rows.
class SettingsSection {
  const SettingsSection({
    required this.icon,
    required this.title,
    this.rows = const [],
    this.note,
    this.body,
  });

  final IconData icon;
  final String title;
  final List<Widget> rows;
  final String? note;
  final Widget? body;
}

/// A settings page opened from a row (e.g. Page turning › Gestures).
typedef SettingsPage = ({String title, Widget body});

/// Settings categories in a sidebar, with the chosen one's rows beside it.
/// An open [page] replaces the rows, with a back row to its category
/// ([onClosePage]); picking a category closes it too. On a phone it fills
/// the screen instead, with a header of its own ([SettingsPhoneView]).
class SettingsSplitView extends StatefulWidget {
  const SettingsSplitView({
    required this.sections,
    required this.onClose,
    this.page,
    this.onClosePage,
    this.onSection,
    this.backLabel,
    this.initialSection,
    super.key,
  });

  final List<SettingsSection> sections;

  /// On a phone: the header's close button.
  final VoidCallback onClose;
  final SettingsPage? page;
  final VoidCallback? onClosePage;

  /// A category was picked in the sidebar (closes every open page).
  final VoidCallback? onSection;

  /// The back row's label when the page opened from another page; the
  /// category's name otherwise.
  final String? backLabel;

  /// The category shown first (on a phone held upright, already open rather
  /// than the list); the first one, with the list showing, when null.
  final int? initialSection;

  @override
  State<SettingsSplitView> createState() => _SettingsSplitViewState();
}

class _SettingsSplitViewState extends State<SettingsSplitView> {
  late var _selected = widget.initialSection ?? 0;

  /// Phone held upright only: a category is open instead of the list.
  late var _open = widget.initialSection != null;

  final _paneKey = GlobalKey();

  void _select(int i) {
    (widget.onSection ?? widget.onClosePage)?.call();
    setState(() {
      _selected = i;
      _open = true;
    });
  }

  /// The pane's fixed height: the screen less the card's own frame and
  /// header, at most [_maxHeight]. Fixed, so moving between categories and
  /// pages never resizes the card; a long page scrolls under its title.
  double _height(BuildContext context) {
    final media = MediaQuery.of(context);
    final available = media.size.height - media.padding.vertical - _cardChrome;
    return available.clamp(_minHeight, _maxHeight).toDouble();
  }

  /// [child] scrolling on its own, from the top for each category and page.
  Widget _scrolling(Widget child) => SingleChildScrollView(
    key: ValueKey((_selected, widget.page?.body)),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final sections = widget.sections;
    final section = sections[_selected];
    final page = widget.page;
    if (PhoneScreen.either(context)) {
      return SettingsPhoneView(
        sections: sections,
        selected: _selected,
        open: _open,
        paneKey: _paneKey,
        page: page,
        backLabel: widget.backLabel,
        onSelect: _select,
        onList: () => setState(() => _open = false),
        onClosePage: widget.onClosePage ?? () {},
        onClose: widget.onClose,
      );
    }
    final body = section.body;
    // A page's back row and title stay put; its content scrolls.
    final detail = page == null && body != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
                child: Text(
                  section.title,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
              ),
              Expanded(child: _scrolling(body)),
            ],
          )
        : page == null
        ? _scrolling(
            SettingsGroup(
              title: section.title.toUpperCase(),
              note: section.note,
              rows: section.rows,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              SettingsNavItem(
                icon: TablerIcons.chevron_left,
                directionalIcon: true,
                label: widget.backLabel ?? section.title,
                onTap: widget.onClosePage ?? () {},
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Text(
                  page.title,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
              ),
              Expanded(child: _scrolling(page.body)),
            ],
          );
    return SizedBox(
      height: _height(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 168,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                spacing: 2,
                children: [
                  for (final (i, s) in sections.indexed)
                    SettingsNavItem(
                      icon: s.icon,
                      label: s.title,
                      selected: i == _selected,
                      onTap: () => _select(i),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: detail),
        ],
      ),
    );
  }
}

/// The card's frame around the pane: outer margin, padding, title row.
const _cardChrome = 132.0;
const _minHeight = 240.0;
const _maxHeight = 600.0;

/// A sidebar category, amber when [selected]; with [opens], a chevron.
class SettingsNavItem extends StatelessWidget {
  const SettingsNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.opens = false,
    this.directionalIcon = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool opens;

  /// [icon] points along the reading direction (a back chevron): mirrored
  /// in right-to-left languages.
  final bool directionalIcon;

  @override
  Widget build(BuildContext context) {
    final color = selected ? EncoreColors.amber : EncoreColors.textPrimary;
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
              SizedBox(
                width: 20,
                child: AppIcon(
                  icon,
                  size: 15,
                  color: color,
                  directional: directionalIcon,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: TextSize.body, color: color),
                ),
              ),
              if (opens)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 11,
                  color: EncoreColors.iconFaint,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
