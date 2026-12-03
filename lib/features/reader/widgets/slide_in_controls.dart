import 'package:material_ui/material_ui.dart';

/// Positions a control bar in the reader's stack and slides/fades it in from
/// [from] when [visible].
class SlideInControls extends StatefulWidget {
  const SlideInControls({
    required this.visible,
    required this.from,
    this.child,
    this.builder,
    this.top,
    this.bottom,
    this.horizontal = 0,
    super.key,
  }) : assert((child == null) != (builder == null));

  final bool visible;
  final Offset from;
  final Widget? child;
  final WidgetBuilder? builder;
  final double? top;
  final double? bottom;
  final double horizontal;

  @override
  State<SlideInControls> createState() => _SlideInControlsState();
}

class _SlideInControlsState extends State<SlideInControls> {
  Widget? _builtChild;

  /// Short, so the controls answer a tap on the page at once.
  static const _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    if (widget.visible) _builtChild = widget.builder?.call(context);
    return Positioned(
      top: widget.top,
      bottom: widget.bottom,
      left: widget.horizontal,
      right: widget.horizontal,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedSlide(
          offset: widget.visible ? Offset.zero : widget.from,
          duration: _duration,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: widget.visible ? 1 : 0,
            duration: _duration,
            onEnd: () {
              if (!widget.visible && _builtChild != null) {
                setState(() => _builtChild = null);
              }
            },
            child: widget.child ?? _builtChild ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
