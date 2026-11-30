import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Tap-zone hints shown with the controls: chevrons at the edges and a
/// gesture cheat-sheet pill above the seek bar.
class ZoneHints extends StatelessWidget {
  const ZoneHints({required this.visible, super.key});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;
    Widget chevron(FaIconData icon) => Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.7),
        shape: BoxShape.circle,
      ),
      child: Center(child: Fa(icon, size: 13, color: EncoreColors.white(0.9))),
    );
    final dot = Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(
        color: EncoreColors.white(0.3),
        shape: BoxShape.circle,
      ),
    );
    final hint = EncoreText.sans(size: 11, color: EncoreColors.white(0.8));
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Stack(
          children: [
            Positioned(
              left: 12,
              top: 0,
              bottom: 0,
              child: Center(child: chevron(FontAwesomeIcons.chevronLeft)),
            ),
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: Center(child: chevron(FontAwesomeIcons.chevronRight)),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 92 + MediaQuery.paddingOf(context).bottom,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.ink.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Color(0x40000000), blurRadius: 12),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Fa(
                            FontAwesomeIcons.handPointer,
                            size: 11,
                            color: EncoreColors.amber,
                          ),
                          const SizedBox(width: 6),
                          Text('Tap center to hide', style: hint),
                        ],
                      ),
                      dot,
                      if (wide) ...[
                        Text('Double-tap for display', style: hint),
                        dot,
                      ],
                      Text('Hold to annotate', style: hint),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "2 / 4" pill flashed in the corner when turning pages with controls hidden.
class PagePill extends StatelessWidget {
  const PagePill({required this.label, required this.visible, super.key});

  final String label;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: EncoreText.sans(size: 12, weight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

/// Floating annotation toolbar (tools, colors, undo/clear, Done).
class AnnotationBar extends StatefulWidget {
  const AnnotationBar({required this.onDone, super.key});

  final VoidCallback onDone;

  @override
  State<AnnotationBar> createState() => _AnnotationBarState();
}

class _AnnotationBarState extends State<AnnotationBar> {
  int _tool = 0;
  int _color = 1;

  static const _tools = [
    FontAwesomeIcons.pen,
    FontAwesomeIcons.highlighter,
    FontAwesomeIcons.font,
    FontAwesomeIcons.eraser,
  ];
  static const _colors = [
    Color(0xFF1F2937),
    Color(0xFFDC2626),
    Color(0xFF2563EB),
    Color(0xFF16A34A),
  ];

  @override
  Widget build(BuildContext context) {
    final divider = Container(
      width: 1,
      height: 28,
      color: EncoreColors.white(0.1),
    );
    return FrostedPanel(
      padding: const EdgeInsets.all(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 4),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: EncoreColors.amber,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Annotating',
                  style: EncoreText.sans(size: 12, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
          divider,
          for (var i = 0; i < _tools.length; i++)
            SizedBox.square(
              dimension: 40,
              child: Tap(
                onTap: () => setState(() => _tool = i),
                color: _tool == i ? EncoreColors.amber : Colors.transparent,
                child: Center(
                  child: Fa(
                    _tools[i],
                    size: 15,
                    color: _tool == i ? EncoreColors.ink : Colors.white,
                  ),
                ),
              ),
            ),
          divider,
          for (var i = 0; i < _colors.length; i++)
            GestureDetector(
              onTap: () => setState(() => _color = i),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: _color == i
                      ? Border.all(color: Colors.white, width: 2)
                      : null,
                ),
                child: Center(
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: _colors[i],
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          divider,
          const RoundIconButton(
            icon: FontAwesomeIcons.rotateLeft,
            size: 40,
            iconSize: 15,
            background: Colors.transparent,
          ),
          const RoundIconButton(
            icon: FontAwesomeIcons.trashCan,
            size: 40,
            iconSize: 15,
            background: Colors.transparent,
          ),
          AmberButton(
            label: 'Done',
            height: 40,
            radius: 12,
            fontSize: 13,
            onTap: widget.onDone,
          ),
        ],
      ),
    );
  }
}

/// Amber inset frame around the screen while annotating.
class AnnotationFrame extends StatelessWidget {
  const AnnotationFrame({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: EncoreColors.amber.withValues(alpha: 0.7),
          width: 4,
        ),
      ),
    ),
  );
}
