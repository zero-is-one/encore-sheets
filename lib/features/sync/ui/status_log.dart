import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../model/sync_event.dart';
import 'sync_texts.dart';

/// Progress ("Overall", held below 100% until done) and the time-stamped
/// status log, newest at the bottom, following as lines arrive. Touch and
/// hold copies it. Sideways on a phone it's closer together, for more
/// lines. "Show only differences" hides the comparing lines.
class StatusLog extends StatefulWidget {
  const StatusLog({
    required this.events,
    required this.progress,
    required this.other,
    this.failure,
    super.key,
  });

  final List<SyncEvent> events;
  final double progress;

  /// The other side's name.
  final String other;

  /// Why the sync failed, worded in place of the raw failure line.
  final Object? failure;

  @override
  State<StatusLog> createState() => _StatusLogState();
}

class _StatusLogState extends State<StatusLog> {
  final _scroll = ScrollController();
  bool _onlyDifferences = false;

  @override
  void didUpdateWidget(StatusLog old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _line(BuildContext context, SyncEvent e) {
    final l10n = context.l10n;
    final t = TimeOfDay.fromDateTime(e.at);
    final time =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:'
        '${e.at.second.toString().padLeft(2, '0')}';
    final text = e.kind == SyncEventKind.failed && widget.failure != null
        ? l10n.syncLogFailed(l10n.syncError(widget.failure!))
        : l10n.eventText(e, widget.other);
    return '$time  $text';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = [
      for (final e in widget.events)
        if (!_onlyDifferences || e.isDifference) e,
    ];
    final pct = (widget.progress * 100).floor();
    final sideways = PhoneScreen.sideways(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.syncOverall,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
            const Spacer(),
            Text(
              '$pct%',
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: widget.progress,
            minHeight: 8,
            backgroundColor: EncoreColors.fillActive,
            color: widget.progress >= 1
                ? EncoreColors.emerald
                : EncoreColors.amber,
          ),
        ),
        SizedBox(height: sideways ? 6 : 12),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: sideways ? 2 : 10,
            ),
            decoration: BoxDecoration(
              color: EncoreColors.ink,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: EncoreColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.syncStatusHeader,
                        style: EncoreText.label(
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ),
                    Checkbox(
                      value: _onlyDifferences,
                      activeColor: EncoreColors.amber,
                      visualDensity: sideways
                          ? const VisualDensity(vertical: -2)
                          : null,
                      onChanged: (v) =>
                          setState(() => _onlyDifferences = v ?? false),
                    ),
                    Flexible(
                      child: Text(
                        l10n.syncOnlyDifferences,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: GestureDetector(
                    onLongPress: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: [for (final e in shown) _line(context, e)]
                              .join('\n'),
                        ),
                      );
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(content: Text(l10n.syncLogCopied)),
                      );
                    },
                    child: ListView.builder(
                      controller: _scroll,
                      itemCount: shown.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          _line(context, shown[i]),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.4,
                            color: _color(shown[i].kind),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static Color _color(SyncEventKind k) => switch (k) {
    SyncEventKind.adding ||
    SyncEventKind.addingGroup ||
    SyncEventKind.finished ||
    SyncEventKind.imported => EncoreColors.emerald,
    SyncEventKind.trashing ||
    SyncEventKind.deletingGroup ||
    SyncEventKind.failed => EncoreColors.rose,
    SyncEventKind.receiving || SyncEventKind.sending => const Color(0xFF7DD3FC),
    SyncEventKind.retrying ||
    SyncEventKind.keptParent ||
    SyncEventKind.keptInk ||
    SyncEventKind.noPdf => EncoreColors.attention,
    _ => EncoreColors.textPrimary,
  };
}
