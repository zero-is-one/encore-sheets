import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_mark.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_icon/app_icon_choice.dart';
import '../general_settings.dart';
import 'settings_controls.dart';

/// Settings › More › App icon: the home-screen icon, on tablets and phones.
class AppIconPage extends StatelessWidget {
  const AppIconPage({super.key});

  Future<void> _pick(BuildContext context, AppIconChoice choice) async {
    final g = GeneralSettings.shared;
    if (g.appIcon == choice) return;
    try {
      await AppIconSwitcher.instance.set(choice);
      g.update(() => g.appIcon = choice);
    } on Object catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          context.l10n.settingsAppIconError(friendlyError(context.l10n, e)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppIconSwitcher.instance.supported) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SettingsNote(context.l10n.settingsAppIconUnsupported)],
      );
    }
    return ListenableBuilder(
      listenable: GeneralSettings.shared,
      builder: (context, _) {
        final current = GeneralSettings.shared.appIcon;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final c in AppIconChoice.values)
                  _IconTile(
                    choice: c,
                    selected: c == current,
                    onTap: () => _pick(context, c),
                  ),
              ],
            ),
            SettingsNote(context.l10n.settingsAppIconAndroidNote),
          ],
        );
      },
    );
  }
}

/// An icon preview with its name; amber ring and check when chosen.
class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final AppIconChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: context.l10n.settingsAppIconSemantics(choice.label(context.l10n)),
    child: Tap(
      onTap: onTap,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          spacing: 8,
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: choice.background,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected
                      ? EncoreColors.amber
                      : EncoreColors.white(0.12),
                  width: selected ? 2.5 : 1,
                ),
              ),
              child: EncoreMark(size: 44, color: choice.mark),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                if (selected)
                  const AppIcon(
                    TablerIcons.circle_check_filled,
                    size: 13,
                    color: EncoreColors.amber,
                  ),
                Text(
                  choice.label(context.l10n),
                  style: EncoreText.sans(
                    size: 13,
                    color: selected ? Colors.white : EncoreColors.white(0.7),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
