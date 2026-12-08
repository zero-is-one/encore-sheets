import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A setlist's running order inside its row's wide menu: each score
/// numbered, with its composer. [slot] is marked; tapping a score picks it
/// ([onSlot]), so the menu's Open starts there.
class SetlistRunningOrder extends StatefulWidget {
  const SetlistRunningOrder({
    required this.setlist,
    required this.slot,
    required this.onSlot,
    super.key,
  });

  final Setlist setlist;

  /// The picked slot (index in the running order).
  final int slot;
  final ValueChanged<int> onSlot;

  @override
  State<SetlistRunningOrder> createState() => _SetlistRunningOrderState();
}

class _SetlistRunningOrderState extends State<SetlistRunningOrder> {
  static const _rowHeight = 36.0;

  late final _entries = widget.setlist.availableEntries;

  /// Opens with the picked score in view, a few rows down.
  late final _scroll = ScrollController(
    initialScrollOffset: switch (_entries.indexWhere(
      (e) => e.slot == widget.slot,
    )) {
      final i when i > 3 => (i - 3) * _rowHeight,
      _ => 0,
    },
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: EncoreColors.white(0.04),
      borderRadius: BorderRadius.circular(12),
    ),
    child: ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(6),
      itemExtent: _rowHeight,
      itemCount: _entries.length,
      itemBuilder: (_, i) => _row(_entries[i]),
    ),
  );

  Widget _row(({int slot, Score score}) entry) {
    final on = entry.slot == widget.slot;
    final color = on ? EncoreColors.amber : EncoreColors.white(0.85);
    return Tap(
      onTap: () => widget.onSlot(entry.slot),
      radius: 8,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          spacing: 10,
          children: [
            SizedBox(
              width: 18,
              child: Text(
                '${entry.slot + 1}',
                textAlign: TextAlign.end,
                style: EncoreText.sans(
                  size: 11.5,
                  color: on ? EncoreColors.amber : EncoreColors.white(0.35),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                entry.score.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 12.5, color: color),
              ),
            ),
            if (entry.score.composer.isNotEmpty)
              Flexible(
                flex: 2,
                child: Text(
                  entry.score.composer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.35),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
