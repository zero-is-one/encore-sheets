import 'package:material_ui/material_ui.dart';

import '../../../core/models/setlist.dart';
import '../../../core/storage/app_storage.dart';
import '../settings/setting_entries.dart';
import '../widgets/reader_tools.dart';

/// Something used lately, shown as a pill in the search popover: a past
/// search, a tool, or a setting.
@immutable
class RecentPick {
  const RecentPick.query(String this.query) : tool = null, setting = null;
  const RecentPick.tool(ReaderTool this.tool) : query = null, setting = null;
  const RecentPick.setting(SettingEntry this.setting)
    : query = null,
      tool = null;

  final String? query;
  final ReaderTool? tool;
  final SettingEntry? setting;

  /// As saved: "q:nocturne", "t:display", "s:theme".
  String get key => switch (this) {
    RecentPick(:final tool?) => 't:${tool.name}',
    RecentPick(:final setting?) => 's:${setting.name}',
    _ => 'q:$query',
  };

  /// [key] read back; null for a tool or setting no longer known.
  static RecentPick? fromKey(String key) {
    if (key.length < 2 || key[1] != ':') return null;
    final v = key.substring(2);
    return switch (key[0]) {
      'q' when v.isNotEmpty => RecentPick.query(v),
      't' => switch (ReaderTool.values.asNameMap()[v]) {
        final t? => RecentPick.tool(t),
        null => null,
      },
      's' => switch (SettingEntry.values.asNameMap()[v]) {
        final s? => RecentPick.setting(s),
        null => null,
      },
      _ => null,
    };
  }

  /// Same pick: a search matched without case.
  bool same(RecentPick other) => query != null && other.query != null
      ? query!.toLowerCase() == other.query!.toLowerCase()
      : key == other.key;

  @override
  bool operator ==(Object other) => other is RecentPick && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// What the reader's search popover remembers between uses: the searches,
/// tools and settings used lately, the setlists opened lately (each newest
/// first), and the height its bottom edge was dragged to. Saved to
/// `searches.json`.
class RecentSearches extends ChangeNotifier {
  RecentSearches._();

  static final shared = RecentSearches._().._load();

  /// Searches kept.
  static const keep = 10;

  /// Tools and settings kept, together.
  static const keepUsed = 10;

  /// Setlists kept.
  static const keepSetlists = 10;

  final List<String> _setlists = [];

  /// Ids of the setlists opened lately, newest first.
  List<String> get setlistIds => List.unmodifiable(_setlists);

  /// When each of them was opened.
  final Map<String, DateTime> _openedAt = {};

  /// When setlist [l] was last opened, played or changed; null if that
  /// isn't known.
  DateTime? lastUsed(Setlist l) {
    DateTime? latest;
    for (final at in [_openedAt[l.id], l.playedAt, l.updatedAt, l.addedAt]) {
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  final List<RecentPick> _picks = [];

  /// Searches, tools and settings, newest first.
  List<RecentPick> get picks => List.unmodifiable(_picks);

  /// Past searches alone, newest first.
  List<String> get queries => [for (final p in _picks) ?p.query];

  /// The popover's height after a drag; null until the first drag (it then
  /// reaches down to the keyboard or the bottom of the screen).
  double? height;

  void _load() {
    final j = AppStorage.read('searches');
    if (j == null) return;
    _picks.addAll([
      for (final k in [...?(j['used'] as List?)?.whereType<String>()])
        ?RecentPick.fromKey(k),
    ]);
    _setlists.addAll([...?(j['setlists'] as List?)?.whereType<String>()]);
    if (j['openedAt'] case final Map<Object?, Object?> times) {
      for (final id in _setlists) {
        final at = DateTime.tryParse(times[id] as String? ?? '');
        if (at != null) _openedAt[id] = at;
      }
    }
    height = (j['height'] as num?)?.toDouble();
  }

  void _save() {
    AppStorage.write('searches', {
      'used': [for (final p in _picks) p.key],
      'setlists': _setlists,
      'openedAt': {
        for (final MapEntry(:key, :value) in _openedAt.entries)
          key: value.toIso8601String(),
      },
      'height': height,
    });
    notifyListeners();
  }

  /// Setlist [id] was opened: it goes first among the recent setlists.
  void openedSetlist(String id) {
    _setlists
      ..remove(id)
      ..insert(0, id);
    if (_setlists.length > keepSetlists) {
      _setlists.removeRange(keepSetlists, _setlists.length);
    }
    _openedAt[id] = DateTime.now();
    _openedAt.removeWhere((id, _) => !_setlists.contains(id));
    _save();
  }

  /// Puts [query] first (once, matched without case); blanks are ignored.
  void add(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    used(RecentPick.query(q));
  }

  /// Puts [pick] first, keeping [keep] searches and [keepUsed] tools and
  /// settings.
  void used(RecentPick pick) {
    _picks
      ..removeWhere(pick.same)
      ..insert(0, pick);
    var searches = 0;
    var others = 0;
    _picks.removeWhere(
      (p) => p.query != null ? ++searches > keep : ++others > keepUsed,
    );
    _save();
  }

  void remove(String query) {
    final before = _picks.length;
    _picks.removeWhere((p) => p.query == query);
    if (_picks.length != before) _save();
  }

  /// Nothing remembered: no searches, tools, settings or setlists.
  bool get isEmpty => _picks.isEmpty && _setlists.isEmpty;

  /// Forgets every search, tool, setting and setlist.
  void clear() {
    if (isEmpty) return;
    _picks.clear();
    _setlists.clear();
    _openedAt.clear();
    _save();
  }

  void setHeight(double? value) {
    height = value;
    _save();
  }
}
