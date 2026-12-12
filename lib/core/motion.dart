import 'package:material_ui/material_ui.dart';

/// Reduce motion: the system's setting (Reduce motion on iOS and macOS,
/// Remove animations on Android, animation effects off on Windows) or
/// Settings › Accessibility › Reduce motion, which the app folds into
/// [MediaQueryData.disableAnimations].
abstract final class Motion {
  /// Whether animations are off, for code without a context (page turns
  /// started from a pedal or a timer). [MotionScope] keeps it in step.
  static bool reduced = false;
}

/// [d], or no time at all when animations are off: every shared animation
/// takes its duration through here.
Duration motion(BuildContext context, Duration d) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : d;

/// Copies [MediaQuery.disableAnimationsOf] into [Motion.reduced].
class MotionScope extends StatelessWidget {
  const MotionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Motion.reduced = MediaQuery.disableAnimationsOf(context);
    return child;
  }
}
