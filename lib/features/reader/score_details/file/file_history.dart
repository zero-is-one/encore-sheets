import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// How a [HistoryEntry]'s dot looks.
enum HistoryDot {
  /// What the score has now: filled.
  now,

  /// Something newer to take: an amber ring.
  newer,

  /// The past: a gray ring.
  past,
}

/// One entry of a file's history: a dot on the line that runs down through
/// the entries, a [title] and [details] under it, [action] at the end, and
/// [below] under them all. [first] and [last] end the line at their dot.
class HistoryEntry extends StatelessWidget {
  const HistoryEntry({
    required this.dot,
    required this.title,
    this.details = const [],
    this.action,
    this.below,
    this.first = false,
    this.last = false,
    super.key,
  });

  final HistoryDot dot;
  final String title;
  final List<String> details;
  final Widget? action;
  final Widget? below;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RailPainter(
      dot: dot,
      first: first,
      last: last,
      direction: Directionality.of(context),
    ),
    child: Padding(
      padding: EdgeInsetsDirectional.only(start: 28, bottom: last ? 0 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(title, style: EncoreText.sans(size: TextSize.body)),
                    for (final d in details)
                      Text(
                        d,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
          ?below,
        ],
      ),
    ),
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.dot,
    required this.first,
    required this.last,
    required this.direction,
  });

  final HistoryDot dot;
  final bool first;
  final bool last;
  final TextDirection direction;

  static const _radius = 5.0;

  /// The dot's middle, level with the title's line.
  static const _at = 11.0;

  /// From the dot's middle to where the line goes on.
  static const _gap = _radius + 3;

  @override
  void paint(Canvas canvas, Size size) {
    final x = direction == TextDirection.ltr ? 7.0 : size.width - 7;
    final line = Paint()
      ..color = EncoreColors.fillStrong
      ..strokeWidth = 2;
    if (!first) {
      canvas.drawLine(Offset(x, 0), Offset(x, _at - _gap), line);
    }
    if (!last) {
      canvas.drawLine(Offset(x, _at + _gap), Offset(x, size.height), line);
    }
    canvas.drawCircle(
      Offset(x, _at),
      _radius,
      Paint()
        ..color = switch (dot) {
          HistoryDot.now => EncoreColors.here,
          HistoryDot.newer => EncoreColors.amber,
          HistoryDot.past => EncoreColors.iconFaint,
        }
        ..strokeWidth = 2
        ..style = dot == HistoryDot.now
            ? PaintingStyle.fill
            : PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.dot != dot ||
      old.first != first ||
      old.last != last ||
      old.direction != direction;
}
