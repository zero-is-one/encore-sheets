import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice_log.dart';

/// "Keep a practice log" switch at the top of the Logbook. While it's off
/// the row says so in amber, and the reader records nothing.
class LoggingToggle extends StatelessWidget {
  const LoggingToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final log = PracticeLog.shared;
    return ListenableBuilder(
      listenable: log,
      builder: (context, _) {
        final on = log.enabled;
        void toggle() => log.enabled = !on;
        return Tap(
          onTap: toggle,
          radius: 14,
          color: on
              ? EncoreColors.fillFaint
              : EncoreColors.attention.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppIcon(
                  on ? TablerIcons.clock_record : TablerIcons.clock_pause,
                  size: 18,
                  color: on ? EncoreColors.textPrimary : EncoreColors.attention,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        context.l10n.logbookLoggingTitle,
                        style: EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        on
                            ? context.l10n.logbookLoggingOn
                            : context.l10n.logbookLoggingOff,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: on
                              ? EncoreColors.textMuted
                              : EncoreColors.amber,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                EncoreSwitch(value: on, onTap: toggle),
              ],
            ),
          ),
        );
      },
    );
  }
}
