import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import 'created_filter.dart';
import 'filter_choices.dart';

/// "Last 7 days", or a custom range ("Mar 3 – Apr 12").
String createdFilterLabel(
  AppLocalizations l10n,
  CreatedFilter c,
  DateTime now,
) {
  if (c.days case final d?) return l10n.browseFilterLastDays(d);
  String day(DateTime t) =>
      (t.year == now.year
              ? DateFormat.MMMd(l10n.localeName)
              : DateFormat.yMMMd(l10n.localeName))
          .format(t);
  return c.from == c.to
      ? day(c.from!)
      : l10n.browseFilterDateRange(day(c.from!), day(c.to!));
}

/// The Created section of the Scores and Setlists Filters panels: quick
/// "Last N days" choices and a custom range picked on a calendar. [added]
/// are the creation dates of everything offered, to bound the calendar.
class CreatedFilterSection extends StatelessWidget {
  const CreatedFilterSection({
    required this.value,
    required this.added,
    required this.onChange,
    super.key,
  });

  final CreatedFilter? value;
  final Iterable<DateTime?> added;
  final ValueChanged<CreatedFilter?> onChange;

  Future<void> _pickRange(BuildContext context) async {
    final l10n = context.l10n;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var first = DateTime(today.year - 1);
    for (final t in added) {
      if (t != null && t.isBefore(first)) first = DateTime(t.year);
    }
    final v = value;
    final range = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      initialDateRange: v != null && v.isRange
          ? DateTimeRange(
              start: v.from!.isBefore(first) ? first : v.from!,
              end: v.to!.isAfter(today) ? today : v.to!,
            )
          : null,
      helpText: l10n.browseFilterCreatedBetween,
      // Full screen on a phone-sized window, a centred sheet otherwise.
      builder: (context, child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 680),
          child: child,
        ),
      ),
    );
    if (range != null) onChange(CreatedFilter.between(range.start, range.end));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = value;
    final custom = v != null && v.isRange;
    return FilterSection(
      title: l10n.browseFilterCreated,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in CreatedFilter.presets)
            FilterChoiceChip(
              label: createdFilterLabel(l10n, p, DateTime.now()),
              selected: v == p,
              onTap: () => onChange(v == p ? null : p),
            ),
          FilterChoiceChip(
            label: custom
                ? createdFilterLabel(l10n, v, DateTime.now())
                : l10n.browseFilterCustomRange,
            selected: custom,
            onTap: () => _pickRange(context),
          ),
        ],
      ),
    );
  }
}
