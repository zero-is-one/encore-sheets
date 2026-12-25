import 'package:encore_sheets/features/reader/marks/systems/page_ink.dart';
import 'package:encore_sheets/features/reader/marks/systems/system_finder.dart';

/// What's wrong with the systems found on [page], '' when nothing is.
/// [rows]: the top and bottom staff line of each, as fractions of the page.
/// [at]: where a height on the page is in the picture.
String wrongRows(
  PageGrey page,
  List<(double, double)> rows, [
  double Function(double y)? at,
]) {
  final found = findSystems(page) ?? const [];
  if (found.length != rows.length) {
    return '${found.length} rows, not ${rows.length}';
  }
  final staves = [
    for (final (top, bottom) in rows)
      (at?.call(top) ?? top, at?.call(bottom) ?? bottom),
  ];
  for (final (i, (top, bottom)) in staves.indexed) {
    // Its own staves, and none of the rows above and below.
    final whole =
        found[i].top <= top + 0.002 && found[i].bottom >= bottom - 0.002;
    final alone =
        (i == 0 || found[i].top > staves[i - 1].$2 - 0.002) &&
        (i + 1 == staves.length || found[i].bottom < staves[i + 1].$1 + 0.002);
    if (!whole || !alone) return 'row ${i + 1} is in the wrong place';
  }
  return '';
}
