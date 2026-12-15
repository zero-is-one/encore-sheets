import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Which reader gesture a [GestureIllustration] shows.
enum GestureKind {
  edges,
  center,
  hold,
  twoFingers,
  threeFingers,
  twoFingerHold,
  threeFingerHold,
}

/// A tiny score page showing where a reader gesture lands: shaded zones,
/// touch rings and a finger, drawn from plain shapes and Tabler icons.
class GestureIllustration extends StatelessWidget {
  const GestureIllustration({required this.kind, super.key});

  final GestureKind kind;

  static const width = 84.0;
  static const height = 108.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: EncoreColors.paperWhite,
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: _Staves()),
          ...switch (kind) {
            GestureKind.edges => _edges(),
            GestureKind.center => _center(),
            GestureKind.hold => _hold(),
            GestureKind.twoFingers => _fingers(2),
            GestureKind.threeFingers => _fingers(3),
            GestureKind.twoFingerHold => _fingers(2, hold: true),
            GestureKind.threeFingerHold => _fingers(3, hold: true),
          },
        ],
      ),
    );
  }

  List<Widget> _edges() => [
    _zone(left: 0),
    _zone(right: 0),
    const Positioned(
      left: 4,
      top: 0,
      bottom: 0,
      child: Center(child: _Chevron(TablerIcons.chevron_left)),
    ),
    const Positioned(
      right: 4,
      top: 0,
      bottom: 0,
      child: Center(child: _Chevron(TablerIcons.chevron_right)),
    ),
    _ring(const Offset(width - 11, height / 2), 14),
    _finger(const Offset(width - 11, height / 2)),
  ];

  List<Widget> _center() => [
    // The controls it brings back: a top bar and a seek bar.
    Positioned(left: 0, right: 0, top: 0, child: _bar(12)),
    Positioned(
      left: 8,
      right: 8,
      bottom: 6,
      child: ClipRRect(borderRadius: BorderRadius.circular(4), child: _bar(8)),
    ),
    _ring(const Offset(width / 2, height / 2), 18),
    _finger(const Offset(width / 2, height / 2)),
  ];

  List<Widget> _hold() => [
    Positioned(
      left: width / 2 - 20,
      top: height / 2 - 20,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: EncoreColors.amber.withValues(alpha: 0.2),
          border: Border.all(color: EncoreColors.amber, width: 3),
        ),
      ),
    ),
    _finger(const Offset(width / 2, height / 2)),
  ];

  /// [count] fingertips side by side in the middle, the hand under them,
  /// and the count in a badge; for a [hold], a hold's ring around them.
  List<Widget> _fingers(int count, {bool hold = false}) {
    const gap = 12.0;
    const tipY = height / 2 - 6;
    final first = width / 2 - gap * (count - 1) / 2;
    return [
      if (hold) _ring(const Offset(width / 2, tipY), 26),
      for (var i = 0; i < count; i++) _ring(Offset(first + gap * i, tipY), 7),
      Positioned(
        left: width / 2 - 15,
        top: tipY - 4,
        child: AppIcon(
          count == 3
              ? TablerIcons.hand_three_fingers
              : TablerIcons.hand_two_fingers,
          size: 30,
          color: EncoreColors.ink,
        ),
      ),
      Positioned(
        right: 6,
        top: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: EncoreColors.ink,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '$count',
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          ),
        ),
      ),
    ];
  }

  static Widget _zone({double? left, double? right}) => Positioned(
    left: left,
    right: right,
    top: 0,
    bottom: 0,
    width: width / 4,
    child: ColoredBox(color: EncoreColors.amber.withValues(alpha: 0.22)),
  );

  static Widget _bar(double height) =>
      Container(height: height, color: EncoreColors.ink);

  static Widget _ring(Offset at, double radius, {double opacity = 1}) =>
      Positioned(
        left: at.dx - radius,
        top: at.dy - radius,
        child: Container(
          width: radius * 2,
          height: radius * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: EncoreColors.amber.withValues(alpha: opacity),
              width: 2,
            ),
          ),
        ),
      );

  /// A pointing hand whose fingertip sits on [tip].
  static Widget _finger(Offset tip) => Positioned(
    left: tip.dx - 12,
    top: tip.dy - 3,
    child: const AppIcon(
      TablerIcons.hand_finger,
      size: 24,
      color: EncoreColors.ink,
    ),
  );
}

class _Chevron extends StatelessWidget {
  const _Chevron(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      AppIcon(icon, size: 10, color: const Color(0xFFBA7517));
}

/// Faint staff lines, so the tile reads as a page of music.
class _Staves extends StatelessWidget {
  const _Staves();

  @override
  Widget build(BuildContext context) {
    final line = Container(height: 1, color: const Color(0x22000000));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var s = 0; s < 4; s++)
            Column(spacing: 2, children: [for (var l = 0; l < 5; l++) line]),
        ],
      ),
    );
  }
}
