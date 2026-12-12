import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'created_filter.dart';
import 'filter_choices.dart';

/// "Today", "Last 7 days", or a custom range ("Mar 3 – Apr 12").
String createdFilterLabel(
  AppLocalizations l10n,
  CreatedFilter c,
  DateTime now,
) {
  if (c.days case final d?) {
    return d == 0 ? l10n.browseFilterToday : l10n.browseFilterLastDays(d);
  }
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
/// Today and "N days" segments and Range…, a custom range picked on a calendar
/// (shown under the segments, tap to change). Tapping the chosen segment
/// clears the filter. [added]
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
      stacked: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilterSegments<Object>(
            options: [
              for (final p in CreatedFilter.presets)
                (
                  p,
                  p.days == 0
                      ? l10n.browseFilterToday
                      : l10n.browseFilterDays(p.days!),
                ),
              (#range, l10n.browseFilterRange),
            ],
            selected: custom ? #range : v,
            onTap: (o) {
              if (o == #range) {
                custom ? onChange(null) : _pickRange(context);
              } else {
                onChange(o == v ? null : o as CreatedFilter);
              }
            },
          ),
          if (custom) ...[
            const SizedBox(height: 6),
            // The chosen dates; tap to pick others.
            Tap(
              onTap: () => _pickRange(context),
              radius: 8,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Text(
                      createdFilterLabel(l10n, v, DateTime.now()),
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w500,
                        color: EncoreColors.amber,
                      ),
                    ),
                    const AppIcon(
                      TablerIcons.pencil,
                      size: 12,
                      color: EncoreColors.amber,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
