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
double toolbarPillWidth(BuildContext context, String label) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: toolbarLabelStyle),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return 12 + _pillIconBox + 7 + width + 12 + 2;
}

/// A toolbar button: a 40×40 icon, or an icon and a [label] on a soft pill.
/// [tooltip] names an icon-only button on hover and long-press. While its
/// popover is [active] it turns amber.
class ToolbarButton extends StatefulWidget {
  const ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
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
      (icon, tooltip, label, active, kind, size, filled, instant);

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

  // Read the current callback even when the surface was built for a
  // previous score.
  void _tap() => widget.onTap();

  @override
  void didUpdateWidget(ToolbarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._appearance != widget._appearance) _surface = null;
  }

  @override
  Widget build(BuildContext context) => _surface ??= widget._surface(_tap);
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
