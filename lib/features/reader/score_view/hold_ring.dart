import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// Where the hold ring (for the display options) is shown (null = hidden).
class HoldRingController extends ValueNotifier<Offset?> {
  HoldRingController() : super(null);

  void show(Offset at) => value = at;

  /// Cancels the ring once the finger moves (it's a swipe/scroll, not a hold).
  void moved(Offset to) {
    final start = value;
    if (start != null && (to - start).distance > 10) value = null;
  }

  void hide() => value = null;
}

/// Amber ring that grows under the finger while holding for the display options.
class HoldRing extends StatelessWidget {
  const HoldRing({required this.controller, super.key});

  final HoldRingController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<Offset?>(
        valueListenable: controller,
        builder: (context, at, _) {
          if (at == null) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned(
                left: at.dx - 48,
                top: at.dy - 48,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(at),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOut,
                  builder: (context, t, _) {
                    // Stay invisible for the first 30% so quick taps don't flash.
                    final v = ((t - 0.3) / 0.7).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: v,
                      child: Transform.scale(
                        scale: 0.4 + 0.6 * v,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: EncoreColors.amber.withValues(alpha: 0.1),
                            border: Border.all(
                              color: EncoreColors.amber,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
