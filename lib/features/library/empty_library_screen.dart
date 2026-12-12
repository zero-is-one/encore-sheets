import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/motion.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../reader/open_reader.dart';
import '../reader/practice/metronome.dart';
import '../reader/reader_models.dart';
import '../reader/settings/general_settings.dart';
import '../reader/widgets/import_popover.dart';
import '../reader/widgets/reader_top_bar.dart';
import 'widgets/spotlight.dart';

/// The reader with nothing in it, shown while the library has no scores
/// (first launch): the top bar with no title and only Import working, the
/// rest of the screen dimmed around Import, and a card under it saying to
/// start there. Once a score is added the reader opens on it.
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

  /// Fades the spotlight in, after a short pause.
  late final _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void initState() {
    super.initState();
    if (GeneralSettings.shared.reduceMotion || Motion.reduced) {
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
          // Over the bar, but it lets every touch through to Import.
          if (_target case final target? when !_importOpen)
            IgnorePointer(
              child: LayoutBuilder(
                builder: (context, box) => _spotlight(box.biggest, target),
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

  /// The dim with Import cut out, and the card hanging under it.
  Widget _spotlight(Size size, Rect target) {
    final l10n = context.l10n;
    const width = SpotlightCard.width;
    final left = (target.center.dx - width / 2)
        .clamp(12.0, (size.width - width - 12).clamp(12.0, double.infinity))
        .toDouble();
    return AnimatedBuilder(
      animation: _draw,
      builder: (context, card) {
        final t = Curves.easeOut.transform(_draw.value);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: SpotlightPainter(hole: target.inflate(6), opacity: t),
              ),
            ),
            Positioned(
              left: left,
              top: target.bottom + 6 + SpotlightCard.pointer + 4 - 8 * (1 - t),
              child: Opacity(opacity: t, child: card),
            ),
          ],
        );
      },
      child: SpotlightCard(
        title: l10n.libraryStartHint,
        body: l10n.libraryStartBody,
        pointAt: target.center.dx - left,
      ),
    );
  }
}
