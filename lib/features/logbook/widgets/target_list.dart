import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_match.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart' show touchFirst;
import '../../reader/browse/popover_controls.dart';
import 'target_picker.dart';

/// `TargetPicker`'s menu for a large library: the same rows ([allLabel],
/// then [targets]) with a search field over them, built as they scroll into
/// view. Pops the place in [targets] of the one tapped, or -1 for
/// [allLabel].
class TargetList extends StatefulWidget {
  const TargetList({required this.allLabel, required this.targets, super.key});

  final String allLabel;
  final List<LogbookTarget> targets;

  @override
  State<TargetList> createState() => _TargetListState();
}

class _TargetListState extends State<TargetList> {
  String _query = '';

  /// The places in [TargetList.targets] of those matching the search.
  late List<int> _found = _matches();

  List<int> _matches() {
    final q = foldValue(_query);
    return [
      for (final (i, t) in widget.targets.indexed)
        if (q.isEmpty || foldValue(t.title).contains(q)) i,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = _query.isEmpty;
    return Dialog(
      backgroundColor: EncoreColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: EncoreColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: PopoverSearchField(
                hint: l10n.commonSearch,
                autofocus: !touchFirst(context),
                onSearch: (q) => setState(() {
                  _query = q;
                  _found = _matches();
                }),
              ),
            ),
            Expanded(
              child: _found.isEmpty
                  ? Center(
                      child: Text(
                        l10n.searchNoMatches,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      itemExtent: 44,
                      itemCount: _found.length + (all ? 1 : 0),
                      itemBuilder: (context, n) {
                        final i = !all
                            ? _found[n]
                            : n == 0
                            ? -1
                            : _found[n - 1];
                        return Tap(
                          onTap: () => Navigator.pop(context, i),
                          radius: 10,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: i < 0
                                ? TargetRow(
                                    icon: TablerIcons.target_arrow,
                                    label: widget.allLabel,
                                  )
                                : TargetRow.of(widget.targets[i]),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
