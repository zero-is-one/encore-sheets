import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'reader_dialogs.dart';

/// Reader settings: control visibility and gesture switches.
class ReaderSettingsCard extends StatelessWidget {
  const ReaderSettingsCard({
    required this.prefs,
    required this.onChanged,
    required this.onClose,
    super.key,
  });

  final ReaderPrefs prefs;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    void flip(void Function() change) {
      change();
      onChanged();
    }

    return ReaderDialog(
      eyebrow: 'ENCORE SHEETS',
      title: 'Reader settings',
      width: 440,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        _sectionLabel('CONTROLS'),
        _Group(
          children: [
            _SwitchRow(
              icon: FontAwesomeIcons.ellipsis,
              highlight: true,
              title: 'Always show seek bar',
              subtitle: 'Keep the page seek bar on screen while the other controls are hidden.',
              value: prefs.alwaysShowSeek,
              onChanged: () =>
                  flip(() => prefs.alwaysShowSeek = !prefs.alwaysShowSeek),
            ),
            _SwitchRow(
              icon: FontAwesomeIcons.eyeSlash,
              title: 'Auto-hide controls on open',
              subtitle:
                  'Tuck the toolbars away a few seconds after a score opens.',
              value: prefs.autoHide,
              onChanged: () => flip(() => prefs.autoHide = !prefs.autoHide),
            ),
            _SwitchRow(
              icon: FontAwesomeIcons.hashtag,
              title: 'Show page number on turn',
              subtitle:
                  'Briefly show the page number when controls are hidden.',
              value: prefs.pagePill,
              onChanged: () => flip(() => prefs.pagePill = !prefs.pagePill),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel('GESTURES'),
        _Group(
          children: [
            _SwitchRow(
              icon: FontAwesomeIcons.handPointer,
              title: 'Tap edges to turn',
              subtitle:
                  'Left and right quarters of the page turn back and forward.',
              value: prefs.tapZones,
              onChanged: () => flip(() => prefs.tapZones = !prefs.tapZones),
            ),
            _SwitchRow(
              icon: FontAwesomeIcons.arrowsLeftRight,
              title: 'Swipe to turn',
              subtitle: 'Swipe left or right anywhere on the page.',
              value: prefs.swipe,
              onChanged: () => flip(() => prefs.swipe = !prefs.swipe),
            ),
            _SwitchRow(
              icon: FontAwesomeIcons.penNib,
              title: 'Hold to annotate',
              subtitle: 'Tap and hold the page to enter annotation mode.',
              value: prefs.holdToAnnotate,
              onChanged: () =>
                  flip(() => prefs.holdToAnnotate = !prefs.holdToAnnotate),
            ),
          ],
        ),
        const SizedBox(height: 24),
        AmberButton(
          label: 'Done',
          height: 44,
          radius: 12,
          fontSize: 14,
          expand: true,
          onTap: onClose,
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(text, style: EncoreText.label(size: 11)),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: EncoreColors.white(0.06)),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.highlight = false,
  });

  final FaIconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final VoidCallback onChanged;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: highlight
                  ? EncoreColors.amber.withValues(alpha: 0.15)
                  : EncoreColors.white(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Fa(
                icon,
                size: 14,
                color: highlight ? EncoreColors.amber : Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.5),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: onChanged,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 44,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? EncoreColors.amber : EncoreColors.white(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 150),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
