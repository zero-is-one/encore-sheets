import '../../../core/window_mode.dart';

/// Whether a score's audio can be changed here (recorded, added, renamed,
/// removed), not only played: a score window saves nothing.
bool get audioEditable => !WindowMode.scoreWindow;

/// A finished recording, and its file (none for the sample takes).
typedef Take = ({String name, Duration length, String? path});

/// The name for a new take: one past the highest "Take N" among [takes],
/// so deleting an earlier take never repeats a name.
String nextTakeName(List<Take> takes) {
  var highest = 0;
  for (final t in takes) {
    final n = RegExp(r'^Take (\d+)$').firstMatch(t.name)?.group(1);
    final i = n == null ? null : int.tryParse(n);
    if (i != null && i > highest) highest = i;
  }
  return 'Take ${highest + 1}';
}
