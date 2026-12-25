import '../../../core/library/library.dart';
import '../../../core/models/setlist.dart';
import '../../../core/storage/app_storage.dart';
import '../engine/items/group_items.dart';
import '../engine/records.dart' show RecordRows, removalsKey;
import '../model/sync_plan.dart' show GroupKind;
import 'library_snapshot.dart';
import 'score_sections.dart' show DocSource;

/// Which entries the user took out of each setlist since the library was
/// last read for a sync. An erased score leaves its setlists by itself, and
/// has its place back if it comes back: not in those it was taken out of
/// before.
abstract final class SetlistRemovals {
  static const _doc = 'sync_removals', _lists = 'lists';

  /// Starts noting them.
  static void install() => LibrarySetlists.edited = _edited;

  static void _edited(Library library, Setlist was, Setlist now) {
    if (!AppStorage.persistent || !identical(library, Library.shared)) return;
    Iterable<String> entries(Setlist l) => itemsOfGroup(
      GroupKind.setlist,
      setlistGroup(l, library),
    ).keys.where((name) => name.startsWith(entryItem));
    final all = _read(AppStorage.read(_doc));
    final old = all[now.uid]?.keys ?? const <String>[];
    final gone = {...old, ...entries(was)}..removeAll(entries(now));
    if (gone.length == old.length && gone.containsAll(old)) return;
    AppStorage.write(_doc, {
      _lists: {
        ...all,
        now.uid: {for (final name in gone) name: true},
      }..removeWhere((_, names) => names.isEmpty),
    });
  }

  static Map<String, Map<String, Object?>> _read(Map<String, Object?>? doc) => {
    for (final MapEntry(:key, :value)
        in ((doc?[_lists] as Map?) ?? const {}).entries)
      if (value is Map) '$key': value.cast(),
  };

  /// Those noted in [docs], as rows beside the records.
  static RecordRows rowsOf(DocSource docs) => {
    for (final MapEntry(:key, :value) in _read(docs.read(_doc)).entries)
      removalsKey(key): value,
  };

  /// What's noted now, to [forget] once the records tell of it.
  static String get noted => '${AppStorage.read(_doc)?[_lists] ?? ''}';

  /// Forgets what was [noted], unless more was since.
  static void forget(String noted) {
    if (noted.length > 2 && noted == SetlistRemovals.noted) {
      AppStorage.write(_doc, const {_lists: <String, Object?>{}});
    }
  }
}
