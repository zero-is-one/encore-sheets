import '../../../core/window_mode.dart';

/// Whether a score's audio can be changed here (recorded, imported, renamed,
/// removed), not only played: a score window saves nothing.
bool get audioEditable => !WindowMode.scoreWindow;

/// A finished recording made in the app, and its file (none for the sample
/// ones).
typedef Take = ({String name, Duration length, String? path});

/// The name for a new recording: one past the highest "Recording N" among
/// [takes], so deleting an earlier one never repeats a name.
String nextTakeName(List<Take> takes) {
  var highest = 0;
  for (final t in takes) {
    final n = RegExp(r'^Recording (\d+)$').firstMatch(t.name)?.group(1);
    final i = n == null ? null : int.tryParse(n);
    if (i != null && i > highest) highest = i;
  }
  return 'Recording ${highest + 1}';
}
