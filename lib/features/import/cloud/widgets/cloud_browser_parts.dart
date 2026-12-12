import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../cloud_drive.dart';

/// A square icon button in the browser's header.
class CloudIconButton extends StatelessWidget {
  const CloudIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Tap(
      onTap: onTap,
      radius: 8,
      color: active
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: AppIcon(
          icon,
          size: 16,
          color: active ? EncoreColors.amber : EncoreColors.textPrimary,
        ),
      ),
    ),
  );
}

/// The open folder's path from the top ([top] names it): tap a part to go
/// back to it.
class CloudBreadcrumbs extends StatelessWidget {
  const CloudBreadcrumbs({
    required this.top,
    required this.path,
    required this.onGo,
    super.key,
  });

  final String top;
  final List<CloudEntry> path;

  /// Goes to the folder this many levels down (0: the top). Null while
  /// busy.
  final ValueChanged<int>? onGo;

  @override
  Widget build(BuildContext context) {
    final names = [top, for (final f in path) f.name];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Row(
        children: [
          for (var i = 0; i < names.length; i++) ...[
            if (i > 0)
              AppIcon(
                TablerIcons.chevron_right,
                size: 12,
                color: EncoreColors.iconFaint,
                directional: true,
              ),
            Tap(
              onTap: i == names.length - 1 || onGo == null
                  ? null
                  : () => onGo!(i),
              radius: 7,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: Text(
                  names[i],
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: i == names.length - 1
                        ? FontWeight.w500
                        : FontWeight.w400,
                    color: i == names.length - 1
                        ? Colors.white
                        : EncoreColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small capitals heading over folders or files, with an optional
/// action at the end ("Select all").
class CloudSectionHeading extends StatelessWidget {
  const CloudSectionHeading(this.text, {this.action, this.onAction, super.key});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 12, 4, 4),
    child: Row(
      children: [
        Expanded(child: Text(text, style: EncoreText.label())),
        if (action != null)
          Tap(
            onTap: onAction,
            radius: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                action!,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w500,
                  color: EncoreColors.amber,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The field that narrows the open folder to matching names.
class CloudFilterField extends StatelessWidget {
  const CloudFilterField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    padding: const EdgeInsets.only(left: 12),
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      spacing: 8,
      children: [
        AppIcon(TablerIcons.search, size: 15, color: EncoreColors.textMuted),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            autocorrect: false,
            cursorColor: EncoreColors.amber,
            style: EncoreText.sans(size: TextSize.callout),
            decoration: InputDecoration.collapsed(
              hintText: context.l10n.cloudBrowseFilter,
              hintStyle: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => controller.text.isEmpty
              ? const SizedBox(width: 4)
              : Tap(
                  onTap: () {
                    controller.clear();
                    onChanged('');
                  },
                  radius: 8,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: AppIcon(
                      TablerIcons.x,
                      size: 13,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ),
        ),
      ],
    ),
  );
}

/// A centered message, spinner or problem in the browser's body.
class CloudCentered extends StatelessWidget {
  const CloudCentered(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 160),
    child: Center(child: child),
  );
}

/// Muted body text in the browser.
class CloudMuted extends StatelessWidget {
  const CloudMuted(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    ),
  );
}

/// The amber spinner while a folder loads.
class CloudSpinner extends StatelessWidget {
  const CloudSpinner({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 22,
    height: 22,
    child: CircularProgressIndicator(strokeWidth: 2, color: EncoreColors.amber),
  );
}
