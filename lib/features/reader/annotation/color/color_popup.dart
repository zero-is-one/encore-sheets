import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/ink_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../rail/tool_settings.dart';
import 'color_picker.dart';

/// The last swatch of a color row: it opens the color picker in a popup
/// pointing at it. The popup floats over everything, so nothing around the
/// swatch moves. A tap outside, Escape or the × closes the popup and
/// nothing else.
///
/// Every color picker opens from here, so they all behave the same. Given
/// a [session] it offers Pick from page; while that is on, taps outside
/// reach the page.
class ColorPopupSwatch extends StatefulWidget {
  const ColorPopupSwatch({
    required this.color,
    required this.inRow,
    required this.onChanged,
    this.session,
    this.onOpen,
    super.key,
  });

  /// The color now, if there is one; [inRow] when the row has a swatch for
  /// it. One that it hasn't shows in this swatch.
  final Color? color;
  final bool inRow;
  final ValueChanged<Color> onChanged;
  final AnnotationSession? session;

  /// The popup is about to open.
  final VoidCallback? onOpen;

  @override
  State<ColorPopupSwatch> createState() => _ColorPopupSwatchState();
}

class _ColorPopupSwatchState extends State<ColorPopupSwatch> {
  /// The one open: opening another closes it.
  static _ColorPopupSwatchState? _showing;

  bool _open = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // In a popover that was shut but kept built, the popup shuts too.
    if (_open && !TickerMode.valuesOf(context).enabled) {
      _open = false;
      _left();
    }
  }

  @override
  void dispose() {
    if (_open) _left();
    super.dispose();
  }

  void _toggle() {
    if (_open) return _close();
    _showing?._close();
    _showing = this;
    widget.onOpen?.call();
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    setState(() => _open = true);
  }

  void _close() {
    setState(() => _open = false);
    _left();
  }

  /// Escape closes the popup before anything under it hears the key.
  KeyEventResult _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    _close();
    return KeyEventResult.handled;
  }

  /// The popup went: so does Pick from page (after this frame, as the tree
  /// may be locked now).
  void _left() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    if (_showing == this) _showing = null;
    final s = widget.session;
    final pick = s?.onPickColor;
    if (s == null || pick == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (s.onPickColor == pick) s.update(() => s.onPickColor = null);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final swatch = _RainbowSwatch(
      label: context.l10n.colorPickerOpen,
      open: _open,
      color: widget.inRow ? null : widget.color,
      onTap: _toggle,
    );
    if (!_open) return swatch;
    return _Popup(
      color: widget.color ?? InkColors.yellow,
      onChanged: widget.onChanged,
      session: widget.session,
      onClose: _close,
      child: swatch,
    );
  }
}

class _Popup extends StatefulWidget {
  const _Popup({
    required this.color,
    required this.onChanged,
    required this.session,
    required this.onClose,
    required this.child,
  });

  final Color color;
  final ValueChanged<Color> onChanged;
  final AnnotationSession? session;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<_Popup> createState() => _PopupState();
}

class _PopupState extends State<_Popup> {
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: (context, info) => ListenableBuilder(
        // My colors and the view; Pick from page going on and off.
        listenable: Listenable.merge([ToolSettings.shared, ?widget.session]),
        builder: (context, _) => Stack(
          children: [
            if (widget.session?.onPickColor == null)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: context.l10n.commonClose,
                  child: GestureDetector(
                    onTap: widget.onClose,
                    behavior: HitTestBehavior.opaque,
                  ),
                ),
              ),
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _PopupLayout(
                  at: MatrixUtils.transformRect(
                    info.childPaintTransform,
                    Offset.zero & info.childSize,
                  ),
                  safe: safe,
                  keyboard: keyboard,
                ),
                children: [
                  LayoutId(id: _Part.panel, child: _panel()),
                  for (final part in const [_Part.up, _Part.down])
                    LayoutId(
                      id: part,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ArrowPainter(up: part == _Part.up),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      child: widget.child,
    );
  }

  Widget _panel() => FrostedPanel(
    width: _PopupLayout.width,
    opacity: 1,
    borderColor: EncoreColors.fillStrong,
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: ColorPicker(
          color: widget.color,
          onChanged: widget.onChanged,
          session: widget.session,
          onClose: widget.onClose,
        ),
      ),
    ),
  );
}

/// A rainbow with a +, or the picked [color] when it isn't one
/// of the row's. Ringed amber while the popup is [open].
class _RainbowSwatch extends StatelessWidget {
  const _RainbowSwatch({
    required this.label,
    required this.open,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool open;
  final Color? color;
  final VoidCallback onTap;

  static const _rainbow = SweepGradient(
    colors: [
      Color(0xFFFF3B3B),
      Color(0xFFFFD23B),
      Color(0xFF4BE36B),
      Color(0xFF3BD6FF),
      Color(0xFF4B6BFF),
      Color(0xFFD23BFF),
      Color(0xFFFF3B3B),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = color;
    final ring = open
        ? EncoreColors.amber
        : c != null
        ? Colors.white
        : Colors.transparent;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        expanded: open,
        // It holds the chosen color when that isn't one of the row's.
        selected: c != null,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox.square(
            dimension: 32,
            child: Center(
              child: Container(
                width: 26,
                height: 26,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: 2),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c,
                    gradient: c == null ? _rainbow : null,
                  ),
                  child: c == null
                      ? Center(
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: EncoreColors.ink,
                            ),
                            child: const AppIcon(
                              TablerIcons.plus,
                              size: 9,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Part { panel, up, down }

/// Puts the panel under the swatch [at], over it when there is no room
/// below, or beside it in a short window, then clear of the [keyboard].
/// The arrow shows while the panel is right under or over the swatch.
class _PopupLayout extends MultiChildLayoutDelegate {
  _PopupLayout({required this.at, required this.safe, required this.keyboard});

  final Rect at;
  final EdgeInsets safe;
  final double keyboard;

  static const width = 280.0;

  /// Room for the picker with a row of My colors. The side is chosen by
  /// this, not by the panel's own height, so it doesn't jump from one side
  /// to the other as the picker's views change.
  static const _height = 470.0;
  static const _margin = 8.0;
  static const _gap = 8.0;
  static const _arrow = Size(18, 9);

  @override
  void performLayout(Size size) {
    final area = Rect.fromLTRB(
      safe.left + _margin,
      safe.top + _margin,
      size.width - safe.right - _margin,
      size.height - safe.bottom - _margin,
    );
    final bottom = math.min(area.bottom, size.height - keyboard - _margin);
    final below = area.bottom - at.bottom - _gap;
    final above = at.top - _gap - area.top;
    final under = below >= _height;
    final over = !under && above >= _height;
    final free = math.max(0.0, bottom - area.top);
    final room = under ? below : (over ? above : area.height);
    final panel = layoutChild(
      _Part.panel,
      BoxConstraints(
        maxWidth: math.max(0, area.width),
        maxHeight: math.max(0, math.min(room, free)),
      ),
    );

    double x(double left) =>
        left.clamp(area.left, math.max(area.left, area.right - panel.width));
    double y(double top) =>
        top.clamp(area.top, math.max(area.top, bottom - panel.height));

    final centered = x(at.center.dx - panel.width / 2);
    final Offset want;
    if (under) {
      want = Offset(centered, at.bottom + _gap);
    } else if (over) {
      want = Offset(centered, at.top - _gap - panel.height);
    } else {
      final left = at.right + _gap + panel.width <= area.right
          ? at.right + _gap
          : at.left - _gap - panel.width >= area.left
          ? at.left - _gap - panel.width
          : centered;
      want = Offset(left, at.center.dy - panel.height / 2);
    }
    final place = Offset(want.dx, y(want.dy));
    positionChild(_Part.panel, place);

    void arrow(_Part part, {required bool shown, required double top}) {
      layoutChild(part, BoxConstraints.tight(shown ? _arrow : Size.zero));
      positionChild(part, Offset(at.center.dx - _arrow.width / 2, top));
    }

    // Each runs a pixel into the panel, over its edge.
    final still = place == want;
    arrow(_Part.up, shown: under && still, top: place.dy - _arrow.height + 1);
    arrow(_Part.down, shown: over && still, top: place.dy + panel.height - 1);
  }

  @override
  bool shouldRelayout(_PopupLayout old) =>
      old.at != at || old.safe != safe || old.keyboard != keyboard;
}

/// The popup's arrow: the panel's ink, edged like it but for the base.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.up});

  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final base = up ? size.height : 0.0;
    final tip = up ? 0.0 : size.height;
    final path = Path()
      ..moveTo(0, base)
      ..lineTo(size.width / 2, tip)
      ..lineTo(size.width, base);
    canvas
      ..drawPath(path, Paint()..color = EncoreColors.ink)
      ..drawPath(
        path,
        Paint()
          ..color = EncoreColors.fillStrong
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.up != up;
}
