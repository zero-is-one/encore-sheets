import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Tracks the fingers on the page in performance mode. While exactly two
/// are down, [value] is the point between them (the unlock ring shows
/// there); otherwise null.
class UnlockRingController extends ValueNotifier<Offset?> {
  UnlockRingController() : super(null);

  final _down = <int, Offset>{};

  void down(int pointer, Offset at) {
    _down[pointer] = at;
    _update();
  }

  void up(int pointer) {
    _down.remove(pointer);
    _update();
  }

  void _update() {
    if (_down.length != 2) {
      value = null;
      return;
    }
    final [a, b] = _down.values.toList();
    value = (a + b) / 2;
  }
}

/// Amber ring around a lock that fills over [duration] while two fingers
/// hold still in performance mode; when full it calls [onUnlock].
class UnlockRing extends StatelessWidget {
  const UnlockRing({
    required this.controller,
    required this.onUnlock,
    this.duration = const Duration(milliseconds: 1200),
    super.key,
  });

  final UnlockRingController controller;
  final VoidCallback onUnlock;
  final Duration duration;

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
                left: at.dx - 44,
                top: at.dy - 44,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: duration,
                  onEnd: onUnlock,
                  builder: (context, t, _) => SizedBox.square(
                    dimension: 88,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: t,
                          strokeWidth: 5,
                          color: EncoreColors.amber,
                          backgroundColor: EncoreColors.ink.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        const Center(
                          child: AppIcon(
                            TablerIcons.lock_open,
                            size: 26,
                            color: EncoreColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
