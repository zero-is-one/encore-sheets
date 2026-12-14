import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// How far Reflow's search for systems is (`ScoreMarks.zoneSearch`):
/// pages done of the pages it is looking at.
typedef ZoneSearch = ({int done, int total});

/// Builds with Reflow's search for systems: its progress while it runs,
/// then [ready] for a moment once it ends, then neither.
class ReflowSearchBuilder extends StatefulWidget {
  const ReflowSearchBuilder({
    required this.search,
    required this.builder,
    super.key,
  });

  final ValueListenable<ZoneSearch?> search;
  final Widget Function(BuildContext context, ZoneSearch? search, bool ready)
  builder;

  @override
  State<ReflowSearchBuilder> createState() => _ReflowSearchBuilderState();
}

class _ReflowSearchBuilderState extends State<ReflowSearchBuilder> {
  ZoneSearch? _search;
  bool _ready = false;
  Timer? _readyTimer;

  @override
  void initState() {
    super.initState();
    _search = widget.search.value;
    widget.search.addListener(_changed);
  }

  @override
  void didUpdateWidget(ReflowSearchBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search) {
      oldWidget.search.removeListener(_changed);
      widget.search.addListener(_changed);
      _search = widget.search.value;
    }
  }

  @override
  void dispose() {
    widget.search.removeListener(_changed);
    _readyTimer?.cancel();
    super.dispose();
  }

  void _changed() {
    final next = widget.search.value;
    final ended = _search != null && next == null;
    setState(() {
      _search = next;
      if (next != null) _ready = false;
      if (ended) _ready = true;
    });
    if (ended) {
      _readyTimer?.cancel();
      _readyTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _ready = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _search, _ready);
}

/// The line under the score's title in the Reflow bar: "Finding systems ·
/// 9 of 24 pages" while the search runs, "Ready" for a moment after.
class ReflowSearchLabel extends StatelessWidget {
  const ReflowSearchLabel({
    required this.search,
    required this.ready,
    super.key,
  });

  final ZoneSearch? search;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = search;
    final text = s != null
        ? l10n.reflowFindingSystems(s.done, s.total)
        : ready
        ? l10n.reflowReady
        : '';
    return AnimatedOpacity(
      opacity: text.isEmpty ? 0 : 1,
      duration: const Duration(milliseconds: 300),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.caption,
          color: s != null ? EncoreColors.amber : EncoreColors.emerald,
        ),
      ),
    );
  }
}

/// The thin amber line along the bottom of the Reflow bar, filling as
/// pages are done; it fades once the search ends.
class ReflowSearchLine extends StatelessWidget {
  const ReflowSearchLine({required this.search, super.key});

  final ZoneSearch? search;

  @override
  Widget build(BuildContext context) {
    final s = search;
    return AnimatedOpacity(
      opacity: s == null ? 0 : 1,
      duration: const Duration(milliseconds: 400),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: s == null || s.total == 0 ? 1 : s.done / s.total),
          duration: const Duration(milliseconds: 250),
          builder: (context, f, _) => FractionallySizedBox(
            widthFactor: f,
            child: const SizedBox(
              height: 2,
              child: ColoredBox(color: EncoreColors.amber),
            ),
          ),
        ),
      ),
    );
  }
}
