import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'filter_header_controls.dart';

/// The Filters panel of the Scores and Setlists popovers, as overlays for
/// a popover panel [panel] in size: a dimmed backdrop over the list (a tap
/// closes it) and the drawer along the panel's right edge. The list
/// behind updates as filters change; [showLabel] ("Show 12 scores")
/// closes the drawer.
List<Widget> filterDrawerLayer({
  required Size panel,
  required List<Widget> sections,
  required String showLabel,
  required VoidCallback onClose,
  List<ActiveFilter> active = const [],
  VoidCallback? onReset,
}) {
  final width = math.min(360.0, panel.width - 48);
  return [
    Positioned(
      left: 0,
      top: 0,
      width: panel.width,
      height: panel.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x73000000),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ),
    Positioned(
      left: panel.width - width,
      top: 0,
      width: width,
      height: panel.height,
      child: FilterDrawer(
        sections: sections,
        showLabel: showLabel,
        active: active,
        onClose: onClose,
        onReset: onReset,
      ),
    ),
  ];
}

class FilterDrawer extends StatelessWidget {
  const FilterDrawer({
    required this.sections,
    required this.showLabel,
    required this.onClose,
    this.active = const [],
    this.onReset,
    super.key,
  });

  final List<Widget> sections;
  final String showLabel;
  final VoidCallback onClose;

  /// The filters that are on, as removable chips under the title.
  final List<ActiveFilter> active;

  /// Clears every filter; null (nothing to clear) dims the button.
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hairline = BorderSide(color: EncoreColors.divider);
    return Container(
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)),
        border: Border(left: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.browseFilters,
                    style: EncoreText.serif(size: TextSize.title),
                  ),
                ),
                Opacity(
                  opacity: onReset == null ? 0.4 : 1,
                  child: SizedBox(
                    height: 44,
                    child: Tap(
                      onTap: onReset,
                      radius: 10,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            l10n.commonReset,
                            style: EncoreText.sans(
                              size: TextSize.footnote,
                              weight: FontWeight.w500,
                              color: EncoreColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: l10n.commonClose,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Tap(
                      onTap: onClose,
                      radius: 10,
                      child: Center(
                        child: AppIcon(
                          TablerIcons.x,
                          size: 14,
                          color: EncoreColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (active.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in active)
                    SizedBox(height: 30, child: ActiveFilterChip(filter: f)),
                ],
              ),
            ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border(top: hairline)),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                itemCount: sections.length,
                separatorBuilder: (_, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: EncoreColors.divider),
                ),
                itemBuilder: (_, i) => sections[i],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(border: Border(top: hairline)),
            child: AmberButton(
              label: showLabel,
              height: 44,
              radius: 12,
              fontSize: 13,
              expand: true,
              onTap: onClose,
            ),
          ),
        ],
      ),
    );
  }
}
