import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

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
              ? EncoreColors.white(0.04)
              : EncoreColors.amber.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppIcon(
                  on ? TablerIcons.clock_record : TablerIcons.clock_pause,
                  size: 18,
                  color: on ? EncoreColors.white(0.8) : EncoreColors.amber,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        'Keep a practice log',
                        style: EncoreText.sans(
                          size: 14,
                          weight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        on
                            ? 'Records how long you read each score and '
                                  'setlist, and how often you open them.'
                            : 'Off: nothing is being recorded. Turn it on to '
                                  'track your practice time.',
                        style: EncoreText.sans(
                          size: 12,
                          color: on
                              ? EncoreColors.white(0.5)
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
