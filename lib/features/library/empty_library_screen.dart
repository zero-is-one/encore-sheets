import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/open_reader.dart';
import '../reader/practice/metronome.dart';
import '../reader/reader_models.dart';
import '../reader/settings/general_settings.dart';
import '../reader/widgets/import_popover.dart';
import '../reader/widgets/reader_top_bar.dart';
import 'widgets/sketch_arrow.dart';

/// The reader with nothing in it, shown while the library has no scores
/// (first launch): the top bar with no title and only Import working, and
/// a hand-drawn arrow from a short note to the Import button. Once a score
/// is added the reader opens on it.
class EmptyLibraryScreen extends StatefulWidget {
  const EmptyLibraryScreen({super.key});

  @override
  State<EmptyLibraryScreen> createState() => _EmptyLibraryScreenState();
}

class _EmptyLibraryScreenState extends State<EmptyLibraryScreen>
    with SingleTickerProviderStateMixin {
  final _stack = GlobalKey();
  final _import = GlobalKey();
  final _metronome = Metronome();
  bool _importOpen = false;

  /// The Import button, in the screen's coordinates, once laid out.
  Rect? _target;

  /// Draws the arrow on, after a short pause.
  late final _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    if (GeneralSettings.shared.reduceMotion) {
      _draw.value = 1;
    } else {
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) _draw.forward();
      });
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _metronome.dispose();
    super.dispose();
  }

  /// Finds where the Import button is, after each layout.
  void _measure(Duration _) {
    if (!mounted) return;
    final button = _import.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
    if (button == null || stack == null || !button.hasSize) return;
    final at = button.localToGlobal(Offset.zero, ancestor: stack);
    final rect = at & button.size;
    if (rect != _target) setState(() => _target = rect);
  }

  /// Import is the only button that does anything here.
  void _onPop(ReaderPop pop) {
    if (pop == ReaderPop.import) setState(() => _importOpen = !_importOpen);
  }

  /// The menu closed: if scores came in (several, or "Stay here"), open
  /// the reader on the newest.
  void _dismissed() {
    if (!mounted) return;
    setState(() => _importOpen = false);
    final library = Library.shared;
    final first =
        library.visibleScores.firstOrNull ?? library.scores.firstOrNull;
    if (first != null) replaceReader(context, first);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final barBottom = MediaQuery.paddingOf(context).top + 56;
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: Stack(
        key: _stack,
        fit: StackFit.expand,
        children: [
          if (_target case final target?)
            LayoutBuilder(
              builder: (context, box) =>
                  _hint(context, box.biggest, barBottom, target),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ReaderTopBar(
              score: null,
              setlist: null,
              openPop: _importOpen ? ReaderPop.import : null,
              onPop: _onPop,
              onAnnotate: () {},
              metronome: _metronome,
              importKey: _import,
            ),
          ),
          if (_importOpen) ...[
            Positioned.fill(
              top: barBottom,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  if (event.buttons & kPrimaryButton != 0) _dismissed();
                },
              ),
            ),
            PositionedDirectional(
              start: 12,
              top: barBottom,
              child: ImportPopover(onDismiss: _dismissed),
            ),
          ],
        ],
      ),
    );
  }

  /// The note below and beside the Import button, and the arrow up to it.
  Widget _hint(BuildContext context, Size size, double barBottom, Rect target) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final style = EncoreText.serif(
      size: 27,
      weight: FontWeight.w500,
      color: EncoreColors.white(0.82),
    );
    final text = context.l10n.libraryStartHint;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: math.min(size.width - 48, 360));
    final textSize = painter.size;
    painter.dispose();

    // Beside the button (away from the edge), well below the bar.
    final below = ((size.height - barBottom) * 0.3).clamp(120.0, 240.0);
    final half = textSize.width / 2;
    final towards = rtl ? -1.0 : 1.0;
    final cx = (target.center.dx + towards * (half + 100))
        .clamp(half + 24, math.max(half + 24, size.width - half - 24))
        .toDouble();
    final box = Rect.fromCenter(
      center: Offset(cx, barBottom + below),
      width: textSize.width,
      height: textSize.height,
    );

    // From the note's near side if there's room beside it, else its top.
    final tip = Offset(target.center.dx, target.bottom + 10);
    final side = rtl ? box.right + 14 : box.left - 14;
    final roomBeside = (side - tip.dx) * towards >= 40;
    final from = roomBeside
        ? Offset(side, box.center.dy)
        : Offset(box.center.dx, box.top - 10);

    return AnimatedBuilder(
      animation: _draw,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_draw.value);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: SketchArrowPainter(
                  from: from,
                  to: tip,
                  color: EncoreColors.amber.withValues(alpha: 0.9),
                  bend: roomBeside ? ArrowBend.side : ArrowBend.up,
                  progress: t,
                ),
              ),
            ),
            Positioned.fromRect(
              rect: box.inflate(4),
              child: Opacity(
                opacity: Curves.easeOut.transform(
                  (_draw.value * 2.5).clamp(0, 1),
                ),
                child: Transform.rotate(
                  angle: -0.035 * towards,
                  child: Center(
                    child: Text(
                      text,
                      style: style,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
