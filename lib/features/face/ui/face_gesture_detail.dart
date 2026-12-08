import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/app_prefs.dart';
import '../face_gesture.dart';
import '../face_gestures.dart';
import '../face_settings.dart';
import '../face_turner.dart';

/// One gesture's settings: what it does, how big it must be, how long to
/// hold it, and a live meter for trying it (trying never runs the action).
class FaceGestureDetail extends StatelessWidget {
  const FaceGestureDetail({
    required this.gesture,
    required this.turner,
    super.key,
  });

  final FaceGesture gesture;
  final FaceTurner turner;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = turner.settings;
    final setup = settings[gesture];
    void change(VoidCallback c) => settings.update(c);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 22,
        children: [
          Row(
            spacing: 10,
            children: [
              AppIcon(gesture.icon, size: 22, color: EncoreColors.amber),
              Expanded(
                child: Text(
                  gesture.label(l10n),
                  style: EncoreText.serif(size: 22),
                ),
              ),
            ],
          ),
          _Field(
            label: l10n.faceDoes,
            child: _ActionPicker(
              value: setup.action,
              onPick: (a) => change(() => setup.action = a),
            ),
          ),
          _Field(
            label: l10n.faceHowBig,
            value: l10n.faceSizeOf(setup.size, FaceGestureSetup.maxSize),
            ends: (l10n.faceSizeSmall, l10n.faceSizeBig),
            child: _Sizes(
              size: setup.size,
              onPick: (n) => change(() => setup.size = n),
            ),
          ),
          _Field(
            label: l10n.faceHoldFor,
            value: l10n.faceSeconds(setup.hold.toStringAsFixed(2)),
            ends: (l10n.faceHoldQuick, l10n.faceHoldSafe),
            child: SliderTheme(
              data: SliderThemeData(
                activeTrackColor: EncoreColors.amber,
                thumbColor: EncoreColors.amber,
                inactiveTrackColor: EncoreColors.white(0.15),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: setup.hold,
                min: FaceGestureSetup.minHold,
                max: FaceGestureSetup.maxHold,
                divisions: 90,
                label: setup.hold.toStringAsFixed(2),
                onChanged: (v) => change(
                  () => setup.hold = (v * 100).roundToDouble() / 100,
                ),
              ),
            ),
          ),
          _TryIt(
            level: turner.running ? turner.strength(gesture) : 0,
            threshold: thresholdFor(setup.size),
          ),
        ],
      ),
    );
  }
}

/// A labelled setting with its value at the end and, under it, what the
/// two ends mean.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.child,
    this.value,
    this.ends,
  });

  final String label;
  final String? value;
  final (String, String)? ends;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 11.5, color: EncoreColors.white(0.45));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: EncoreText.label(color: EncoreColors.white(0.45)),
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: EncoreText.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
          ],
        ),
        child,
        if (ends case (final a, final b))
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(a, style: muted), Text(b, style: muted)],
          ),
      ],
    );
  }
}

/// The gesture's action, or Nothing, from a menu of every reader action.
class _ActionPicker extends StatelessWidget {
  const _ActionPicker({required this.value, required this.onPick});

  final ReaderAction? value;
  final ValueChanged<ReaderAction?> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A menu can't pick null (that's a dismissal), so items carry the
    // action's index, and -1 for Nothing.
    PopupMenuItem<int> item(ReaderAction? a) => PopupMenuItem(
      value: a?.index ?? -1,
      height: 40,
      child: Text(
        a?.label(l10n) ?? l10n.faceDoesNothing,
        style: EncoreText.sans(
          size: 13.5,
          color: a == value ? EncoreColors.amber : Colors.white,
        ),
      ),
    );
    return PopupMenuButton<int>(
      tooltip: l10n.faceDoes,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      onSelected: (i) => onPick(i < 0 ? null : ReaderAction.values[i]),
      itemBuilder: (_) => [
        item(null),
        for (final a in ReaderAction.values) item(a),
      ],
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: EncoreColors.white(0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value?.label(l10n) ?? l10n.faceDoesNothing,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 13.5,
                  weight: FontWeight.w500,
                  color: value == null ? EncoreColors.white(0.5) : Colors.white,
                ),
              ),
            ),
            AppIcon(
              TablerIcons.chevron_down,
              size: 14,
              color: EncoreColors.white(0.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Six buttons, 1 (a small movement) to 6 (a big one).
class _Sizes extends StatelessWidget {
  const _Sizes({required this.size, required this.onPick});

  final int size;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (var n = FaceGestureSetup.minSize; n <= FaceGestureSetup.maxSize; n++)
        Expanded(
          child: Semantics(
            selected: n == size,
            button: true,
            child: Tap(
              onTap: () => onPick(n),
              radius: 10,
              color: n == size ? EncoreColors.amber : EncoreColors.white(0.06),
              child: SizedBox(
                height: 40,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 3,
                  children: [
                    Text(
                      '$n',
                      style: EncoreText.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: n == size
                            ? EncoreColors.ink
                            : EncoreColors.white(0.6),
                      ),
                    ),
                    Container(
                      width: 6.0 + n * 4,
                      height: 3,
                      decoration: BoxDecoration(
                        color: n == size
                            ? EncoreColors.ink
                            : EncoreColors.white(0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// How far into the gesture the face is right now, with a line where it
/// counts.
class _TryIt extends StatelessWidget {
  const _TryIt({required this.level, required this.threshold});

  final double level;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final over = level >= threshold;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EncoreColors.white(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            l10n.faceTryIt.toUpperCase(),
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
          Semantics(
            label: l10n.faceLevelSemantics(
              (level * 100).round(),
              (threshold * 100).round(),
            ),
            child: SizedBox(
              height: 10,
              child: LayoutBuilder(
                builder: (context, c) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: EncoreColors.white(0.1),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    Container(
                      width: c.maxWidth * level.clamp(0.0, 1.0),
                      decoration: BoxDecoration(
                        color: over
                            ? EncoreColors.amber
                            : EncoreColors.white(0.45),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    PositionedDirectional(
                      start: (c.maxWidth * threshold - 1).clamp(
                        0.0,
                        c.maxWidth - 2,
                      ),
                      top: -4,
                      bottom: -4,
                      child: Container(width: 2, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Text(
            l10n.faceTryItNote,
            style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.45)),
          ),
        ],
      ),
    );
  }
}
