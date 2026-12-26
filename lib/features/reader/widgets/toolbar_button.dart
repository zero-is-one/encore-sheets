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

/// Width of [label] in [style] at normal text size.
double toolbarTextWidth(BuildContext context, String label, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A toolbar button: a 40×40 icon, or an icon and a [label] on a soft pill,
/// or with the label under the icon ([stack]).
/// [tooltip] names an icon-only button on hover and long-press. While its
/// popover is [active] it turns amber.
class ToolbarButton extends StatefulWidget {
  const ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.stack,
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

  /// Puts [label] under the icon ([ToolbarStack]) at this size, not beside
  /// it on a pill.
  final ToolbarStackSize? stack;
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
      (icon, tooltip, label, stack, active, kind, size, filled, instant);

  Widget _surface(VoidCallback onTap) {
    final fg = active ? EncoreColors.amber : EncoreColors.textPrimary;
    final glyph = AppIcon(
      icon,
      size: stack != null ? ToolbarStack.iconSize : size * toolbarIconScale,
      color: fg,
    );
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
    if (stack case final stack?) {
      // The name is small, so holding or hovering still shows it larger.
      return Tooltip(
        message: tooltip,
        child: ToolbarStack(
          size: stack,
          active: active,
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

/// The size the top bar's [ToolbarStack]s share, so all are alike: how wide
/// each is, and how far its name grows with the device's text size.
typedef ToolbarStackSize = ({double width, double textScale});

/// A top bar button with its name under its icon: [leading], then [label].
/// It fills the bar's height and is bare at rest. While [active] or [lit] it
/// turns amber; only [active] also draws a line along the bar's bottom edge,
/// so the line always means an open menu. Acts on press.
class ToolbarStack extends StatelessWidget {
  const ToolbarStack({
    required this.size,
    required this.leading,
    required this.label,
    required this.active,
    required this.onTap,
    this.lit = false,
    super.key,
  });

  static const height = 56.0;
  static const minWidth = 64.0;

  /// The size its icon is drawn at. [AppIcon] draws 20% larger than its
  /// size, so it takes [iconSize].
  static const iconBox = 24.0;
  static const iconSize = iconBox / 1.2;

  /// Each side of the longest name.
  static const padding = 2.0;

  /// Names grow with the device's text size up to here: past it they would
  /// outgrow the bar.
  static const maxTextScale = 1.3;

  /// The amber line of an open menu.
  static const lineKey = ValueKey('toolbar-stack-line');

  /// Room above and below the pressed surface, for its focus ring.
  static const _inset = 4.0;

  final ToolbarStackSize size;
  final Widget leading;
  final String label;

  /// Its popover is open.
  final bool active;

  /// A tool behind it is running (the metronome, a track).
  final bool lit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size.width,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: _inset),
          child: PressTap(
            onPress: onTap,
            // Presses count over the bar's full height.
            minHit: height,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: size.textScale,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 3,
                children: [
                  SizedBox(
                    height: iconBox,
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
        ),
        if (active)
          const PositionedDirectional(
            start: 12,
            end: 12,
            bottom: 0,
            height: 3,
            child: IgnorePointer(
              child: DecoratedBox(
                key: lineKey,
                decoration: BoxDecoration(
                  color: EncoreColors.amber,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                ),
              ),
            ),
          ),
      ],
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
