import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../build_info.dart';
import '../theme/encore_colors.dart';

/// In debug and profile builds, a small label in the bottom corner with
/// the version, branch, commit and build time, so a device shows at a
/// glance which build it runs. Touches pass through it. Release builds
/// show nothing.
class BuildBadge extends StatelessWidget {
  const BuildBadge({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (kReleaseMode) return child;
    return Stack(
      children: [
        child,
        PositionedDirectional(
          start: 0,
          bottom: 0,
          child: IgnorePointer(
            child: SafeArea(
              top: false,
              right: false,
              child: Container(
                margin: const EdgeInsets.all(4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: EncoreColors.scrim,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  BuildInfo.full,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xCCFFFFFF),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
