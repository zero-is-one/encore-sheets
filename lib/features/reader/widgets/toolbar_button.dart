import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/press_tap.dart';

/// A toolbar button's surface: a [PressTap] that acts on press when
/// [instant] (the reader's top bar, whose buttons open menus), else a
/// [Tap] that acts on release.
Widget toolbarSurface({
  required bool instant,
  required VoidCallback onTap,
  required Color color,
  required BoxBorder border,
  required Widget child,
}) => instant
    ? PressTap(onPress: onTap, color: color, border: border, child: child)
    : Tap(onTap: onTap, radius: 8, color: color, border: border, child: child);

/// What a toolbar button does, which sets how its pill looks at rest.
enum ToolbarKind {
  /// Opens a list (Scores, Setlists): a soft fill.
  place,

  /// Import, Annotate, Practice: bare, no fill or outline.
  action,
}

/// How much bigger than its nominal size a toolbar icon is drawn.
const toolbarIconScale = 1.1;

/// The box a pill's icon sits in.
const _pillIconBox = 16 * toolbarIconScale;

/// Text style of a labeled toolbar button.
TextStyle get toolbarLabelStyle => EncoreText.sans(
  size: TextSize.callout,
  weight: FontWeight.w500,
  color: EncoreColors.textPrimary,
);

/// Text style of a name under its icon ([ToolbarStack]).
TextStyle get toolbarStackStyle => EncoreText.sans(
  size: TextSize.caption,
  weight: FontWeight.w500,
  color: EncoreColors.textPrimary,
);

/// Foreground of a toolbar button: amber while its popover is open (or it
/// [lit] a running tool), else white.
Color toolbarForeground({required bool active, bool lit = false}) =>
    active || lit ? EncoreColors.amber : EncoreColors.textPrimary;

/// Background of a toolbar button. [pill] buttons keep a soft fill at rest;
/// icon buttons are bare until open or [lit].
Color toolbarFill({required bool active, bool lit = false, bool pill = false}) {
  if (active && lit) return EncoreColors.amber.withValues(alpha: 0.26);
  if (active || lit) return EncoreColors.amber.withValues(alpha: 0.15);
  return pill ? EncoreColors.fillRaised : Colors.transparent;
}

/// The amber outline that marks a button whose popover is open.
Border toolbarBorder({required bool active}) => Border.all(
  color: active
      ? EncoreColors.amber.withValues(alpha: 0.45)
      : Colors.transparent,
);

/// A thin upright line between groups of toolbar buttons.
class ToolbarDivider extends StatelessWidget {
  const ToolbarDivider({super.key});

  /// Its width, for working out whether labels fit.
  static const width = 1.0;

  @override
  Widget build(BuildContext context) =>
      Container(width: width, height: 20, color: EncoreColors.fillActive);
}

/// Width a [ToolbarButton] pill needs for [label] at the device's text size:
/// padding, icon, gap, text, padding, and the 1px border each side.
double toolbarPillWidth(BuildContext context, String label) =>
    12 +
    _pillIconBox +
    7 +
    _textWidth(
      context,
      label,
      toolbarLabelStyle,
      MediaQuery.textScalerOf(context),
    ) +
    12 +
    2;

/// Width a [ToolbarStack] needs for [label] at the device's text size.
double toolbarStackWidth(BuildContext context, String label) => math.max(
  ToolbarStack.minWidth,
  _textWidth(
        context,
        label,
        toolbarStackStyle,
        MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: ToolbarStack.maxTextScale),
      ) +
      2 * ToolbarStack.padding,
);

double _textWidth(
  BuildContext context,
  String text,
  TextStyle style,
  TextScaler scaler,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: scaler,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A toolbar button: a 40×40 icon, or an icon and a [label] on a soft pill,
/// or with the label under the icon ([stacked]).
/// [tooltip] names an icon-only button on hover and long-press. While its
/// popover is [active] it turns amber.
class ToolbarButton extends StatefulWidget {
  const ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.stacked = false,
    this.active = false,
    this.kind = ToolbarKind.place,
    this.size = 16,
    this.filled = false,
    this.instant = false,
    super.key,
  });

  /// Acts on press instead of release (see [toolbarSurface]).
  final bool instant;

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;

  /// Puts [label] under the icon ([ToolbarStack]), not beside it on a pill.
  final bool stacked;
  final bool active;

  /// How its pill looks at rest; see [ToolbarKind].
  final ToolbarKind kind;
  final double size;

  /// Keeps the soft pill fill on the bare 40×40 icon too, so it matches the
  /// labeled pills it stands in for (the reader's top bar).
  final bool filled;

  @override
  State<ToolbarButton> createState() => _ToolbarButtonState();

  // Score changes replace the callbacks, but usually leave the tooltip,
  // focus handling, press target and icon exactly as they were.
  Object get _appearance =>
      (icon, tooltip, label, stacked, active, kind, size, filled, instant);

  Widget _surface(VoidCallback onTap) {
    final fg = active ? EncoreColors.amber : EncoreColors.textPrimary;
    final glyph = AppIcon(icon, size: size * toolbarIconScale, color: fg);
    final text = label;
    if (text == null) {
      return Tooltip(
        message: tooltip,
        child: HitArea(
          child: SizedBox.square(
            dimension: 40,
            child: toolbarSurface(
              instant: instant,
              onTap: onTap,
              color: toolbarFill(active: active, pill: filled),
              border: toolbarBorder(active: active),
              child: Center(child: glyph),
            ),
          ),
        ),
      );
    }
    if (stacked) {
      // The name is small, so holding or hovering still shows it larger.
      return Tooltip(
        message: tooltip,
        child: ToolbarStack(
          active: active,
          instant: instant,
          onTap: onTap,
          leading: glyph,
          label: text,
        ),
      );
    }
    // A labeled button already says what it is.
    return ToolbarPill(
      active: active,
      kind: kind,
      instant: instant,
      onTap: onTap,
      leading: glyph,
      label: Text(
        text,
        style: toolbarLabelStyle.copyWith(
          color: toolbarForeground(active: active),
        ),
      ),
    );
  }
}

class _ToolbarButtonState extends State<ToolbarButton> {
  Widget? _surface;

  /// [EncoreColors.highContrast] when [_surface] was built.
  bool _contrast = EncoreColors.highContrast;

  // Read the current callback even when the surface was built for a
  // previous score.
  void _tap() => widget.onTap();

  @override
  void didUpdateWidget(ToolbarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._appearance != widget._appearance) _surface = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_contrast != EncoreColors.highContrast) {
      _contrast = EncoreColors.highContrast;
      _surface = null;
    }
    return _surface ??= widget._surface(_tap);
  }
}

/// A toolbar button with its name under its icon: [leading], then [label].
/// Bare at rest, so both fit the bar's height; amber like the others while
/// [active] or [lit].
class ToolbarStack extends StatelessWidget {
  const ToolbarStack({
    required this.leading,
    required this.label,
    required this.active,
    required this.onTap,
    this.lit = false,
    this.instant = false,
    super.key,
  });

  static const height = 48.0;
  static const minWidth = 48.0;

  /// Each side of the name.
  static const padding = 5.0;

  /// Names grow with the device's text size up to here: past it they would
  /// outgrow the bar.
  static const maxTextScale = 1.3;

  /// Acts on press instead of release (see [toolbarSurface]).
  final bool instant;

  final Widget leading;
  final String label;

  /// Its popover is open.
  final bool active;

  /// A tool behind it is running (the metronome, a track).
  final bool lit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: toolbarStackWidth(context, label),
    height: height,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: toolbarSurface(
        instant: instant,
        onTap: onTap,
        color: toolbarFill(active: active, lit: lit),
        border: toolbarBorder(active: active),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            SizedBox(
              height: _pillIconBox,
              child: Center(child: leading),
            ),
            // The tooltip around it names the button to screen readers.
            ExcludeSemantics(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: toolbarStackStyle.copyWith(
                  color: toolbarForeground(active: active, lit: lit),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The pill shape of a labeled toolbar button: [leading], then [label].
class ToolbarPill extends StatelessWidget {
  const ToolbarPill({
    required this.leading,
    required this.label,
    required this.active,
    required this.onTap,
    this.lit = false,
    this.kind = ToolbarKind.place,
    this.instant = false,
    super.key,
  });

  /// Acts on press instead of release (see [toolbarSurface]).
  final bool instant;

  final Widget leading;
  final Widget label;

  /// See [ToolbarButton.kind].
  final ToolbarKind kind;

  /// Its popover is open.
  final bool active;

  /// A tool behind it is running (the metronome, a track).
  final bool lit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: toolbarSurface(
        instant: instant,
        onTap: onTap,
        color: toolbarFill(
          active: active,
          lit: lit,
          pill: kind == ToolbarKind.place,
        ),
        border: toolbarBorder(active: active),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              SizedBox.square(
                dimension: _pillIconBox,
                child: Center(child: leading),
              ),
              label,
            ],
          ),
        ),
      ),
    );
  }
}
