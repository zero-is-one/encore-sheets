import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// App mark and name at the top of the sidebar.
class SidebarBrand extends StatelessWidget {
  const SidebarBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: EncoreColors.amber,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x59F5B841),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: const Center(
              child: Fa(
                FontAwesomeIcons.music,
                size: 15,
                color: EncoreColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Encore Sheets',
                style: EncoreText.serif(size: 18, height: 1),
              ),
              const SizedBox(height: 4),
              Text(
                'Your music library',
                style: EncoreText.sans(
                  size: 10.5,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small caps section heading, with an optional add button.
class SidebarSectionLabel extends StatelessWidget {
  const SidebarSectionLabel(this.text, {this.onAdd, super.key});

  final String text;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: EncoreText.label())),
          if (onAdd != null)
            SizedBox.square(
              dimension: 24,
              child: Tap(
                onTap: onAdd,
                radius: 6,
                child: Center(
                  child: Fa(
                    FontAwesomeIcons.plus,
                    size: 11,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One sidebar row: icon, label and a count on the right.
class SidebarNavItem extends StatelessWidget {
  const SidebarNavItem({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
    this.active = false,
    this.leading,
    this.countHighlight = false,
    super.key,
  });

  final FaIconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;
  final bool active;
  final Widget? leading;
  final bool countHighlight;

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : EncoreColors.white(0.7);
    return SizedBox(
      height: 40,
      child: Tap(
        onTap: onTap,
        color: active ? EncoreColors.white(0.09) : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(
                  child:
                      leading ??
                      Fa(
                        icon,
                        size: 13,
                        color: active ? EncoreColors.amber : fg,
                      ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 13.5,
                    weight: active ? FontWeight.w500 : FontWeight.w400,
                    color: fg,
                  ),
                ),
              ),
              Text(
                count,
                style: EncoreText.sans(
                  size: 11,
                  weight: countHighlight ? FontWeight.w600 : FontWeight.w400,
                  color: countHighlight
                      ? EncoreColors.amber
                      : EncoreColors.white(0.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sync and storage status above the Settings item.
class SidebarFooter extends StatelessWidget {
  const SidebarFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Fa(
                      FontAwesomeIcons.solidCloud,
                      size: 12,
                      color: EncoreColors.emerald,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Synced · 2 min ago',
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.75),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: 0.23,
                    minHeight: 6,
                    backgroundColor: EncoreColors.white(0.1),
                    color: EncoreColors.white(0.5),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '1.2 GB of 5 GB used',
                  style: EncoreText.sans(
                    size: 10.5,
                    color: EncoreColors.white(0.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SidebarNavItem(
            icon: FontAwesomeIcons.gear,
            label: 'Settings',
            count: '',
            onTap: () {},
          ),
        ],
      ),
    );
  }
}
