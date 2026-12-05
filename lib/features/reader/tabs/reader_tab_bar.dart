import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'reader_tabs.dart';

/// The reader's tab bar, above the toolbar: a tab per open score (its
/// title, and × to close it), sharing the width like a browser's tabs and
/// scrolling once they no longer fit, then + for a new tab.
class ReaderTabBar extends StatelessWidget {
  const ReaderTabBar({
    required this.tabs,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
    super.key,
  });

  static const height = 40.0;
  static const _minTab = 112.0;
  static const _maxTab = 240.0;
  static const _add = 40.0;

  final ReaderTabs tabs;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tabs,
    builder: (context, _) => _bar(context),
  );

  Widget _bar(BuildContext context) {
    final l10n = context.l10n;
    final list = tabs.tabs;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxWidth - _add - 4;
          final width = (room / list.length).clamp(_minTab, _maxTab);
          return Row(
            children: [
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, t) in list.indexed)
                        SizedBox(
                          width: width,
                          child: _Tab(
                            key: ObjectKey(t),
                            title: t.blank
                                ? l10n.tabsNew
                                : t.score?.title ?? '',
                            inSetlist: !t.blank && t.setlistId != null,
                            active: i == tabs.active,
                            closable: list.length > 1,
                            closeLabel: l10n.tabsClose,
                            onTap: () => onSelect(i),
                            onClose: () => onClose(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: l10n.tabsNew,
                child: RoundIconButton(
                  icon: TablerIcons.plus,
                  size: 32,
                  iconSize: 14,
                  background: EncoreColors.white(0.06),
                  foreground: EncoreColors.white(0.8),
                  onTap: onAdd,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.title,
    required this.inSetlist,
    required this.active,
    required this.closable,
    required this.closeLabel,
    required this.onTap,
    required this.onClose,
    super.key,
  });

  final String title;
  final bool inSetlist;
  final bool active;
  final bool closable;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final color = active ? EncoreColors.amber : EncoreColors.white(0.7);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4, top: 4, bottom: 4),
      child: Semantics(
        selected: active,
        button: true,
        child: Tap(
          onTap: onTap,
          radius: 10,
          color: active
              ? EncoreColors.amber.withValues(alpha: 0.14)
              : EncoreColors.white(0.04),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, end: 2),
            child: Row(
              children: [
                if (inSetlist) ...[
                  AppIcon(TablerIcons.playlist, size: 12, color: color),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: 12.5,
                      weight: active ? FontWeight.w600 : FontWeight.w400,
                      color: color,
                    ),
                  ),
                ),
                if (closable)
                  Tooltip(
                    message: closeLabel,
                    child: RoundIconButton(
                      icon: TablerIcons.x,
                      size: 28,
                      iconSize: 11,
                      background: Colors.transparent,
                      foreground: EncoreColors.white(0.55),
                      onTap: onClose,
                    ),
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
