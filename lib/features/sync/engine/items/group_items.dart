import '../../../../core/values/value_match.dart' show foldValue;
import '../../model/item_record.dart';
import '../../model/snapshot.dart';
import '../../model/sync_plan.dart';
import 'page_layout.dart' show missingFile;
import 'score_items.dart'
    show docItem, fieldItem, fileOf, isMissing, lacksFile, linkItem;

/// Names of items: a setlist's entries, slots and notes, a library's categories,
/// the values in them, its setlist folders and their places, and
/// arrangements ([isOrder]).
const entryItem = 'e/', slotItem = 'n/', categoryItem = 'c/';
const noteItem = 's/';
const listedItem = 'cv/', folderItem = 'k/', placeItem = 'p/';
const orderItem = 'order', categoriesOrder = 'corder', valuesOrder = 'vorder/';

/// Setlist, library or paper [g] taken apart.
Items itemsOfGroup(GroupKind kind, SideGroup g) => switch (kind) {
  GroupKind.setlist => _setlist(g),
  GroupKind.library => _library(g),
  GroupKind.paper => {
    ..._fields(g.data, const {'pages', 'pdf', missingFile}),
    docItem: {
      'h': (g.pdf ?? FileRef.inData(g.data, missingFile))?.hash ?? '',
      'pages': g.data['pages'],
      fileOf: ?(g.data['pdf'] ?? g.data[missingFile]),
      if (g.pdf == null) isMissing: true,
    },
  },
};

/// When the part of [g] item [name] is in was last edited.
DateTime groupItemAt(SideGroup g, String name) {
  if (name.startsWith(folderItem) || name.startsWith(placeItem)) {
    final folders = g.data[libraryFoldersKey];
    final at = DateTime.tryParse(
      folders is Map ? '${folders['at'] ?? ''}' : '',
    );
    if (at != null) return at.toUtc();
  }
  return g.at;
}

/// [kind] put together again from its items. [foldersAt]: when a library's
/// setlist folders last changed.
Map<String, Object?> composeGroup(
  GroupKind kind,
  Items items, {
  DateTime? foldersAt,
}) => switch (kind) {
  GroupKind.setlist => {
    ..._named(items, fieldItem),
    'entries': [
      for (final name in _order(items, orderItem))
        if (items[name] case final Map<Object?, Object?> e)
          {'u': ?e['u'], 't': ?e['~t'], 'n': ?e['n']},
    ],
    if (_notes(items) case final notes when notes.isNotEmpty)
      setlistNotesKey: notes,
  },
  GroupKind.library => _composeLibrary(items, foldersAt),
  GroupKind.paper => {
    ..._named(items, fieldItem),
    if (items[docItem] case final Map<Object?, Object?> d) ...{
      'pages': d['pages'],
      lacksFile(d) ? missingFile : 'pdf': ?d[fileOf],
    },
  },
};

Items _fields(Map<String, Object?> data, Set<String> not) => {
  for (final MapEntry(:key, :value) in data.entries)
    if (!not.contains(key) && value != null && value != '' && value != false)
      '$fieldItem$key': value,
};

Items _setlist(SideGroup g) {
  final out = {
    ..._fields(g.data, const {'entries', setlistNotesKey}),
    for (final n in g.setlistNotes) '$noteItem${n['id']}': {...n}..remove('id'),
  };
  final order = <String>[];
  for (final e in g.entries) {
    final uid = e['u'] as String?;
    final name = uid == null
        ? '$slotItem${foldValue('${e['n'] ?? ''}')}'
        : '$entryItem$uid';
    var n = 1;
    var key = name;
    while (out.containsKey(key)) {
      key = '$name#${++n}';
    }
    out[key] = uid == null
        ? {'n': '${e['n'] ?? ''}'}
        : {'u': uid, '~t': ?e['t']};
    order.add(key);
  }
  if (order.isNotEmpty) out[orderItem] = order;
  return out;
}

/// A setlist's notes, the newest first.
List<Map<String, Object?>> _notes(Items items) => [
  for (final e in _named(items, noteItem).entries)
    if (e.value case final Map<Object?, Object?> n)
      {'id': int.parse(e.key), ...n.cast<String, Object?>()},
]..sort((a, b) => (b['id']! as int).compareTo(a['id']! as int));

Items _library(SideGroup g) {
  final categories = [
    for (final c in (g.data['categories'] as List?) ?? const [])
      (c as Map).cast<String, Object?>(),
  ];
  final folders = (g.data[libraryFoldersKey] as Map?) ?? const {};
  String uid(Map<String, Object?> c) => '${c['uid']}';
  List<String> values(Map<String, Object?> c) => [
    ...((c['values'] as List?) ?? const []).cast<String>(),
  ];
  return {
    ..._fields(g.data, const {'categories', libraryFoldersKey}),
    for (final c in categories) ...{
      '$categoryItem${uid(c)}': {...c}..remove('values'),
      for (final v in values(c)) '$listedItem${uid(c)}/${foldValue(v)}': v,
      if (values(c).isNotEmpty)
        '$valuesOrder${uid(c)}': [
          ...{for (final v in values(c)) foldValue(v)},
        ],
    },
    if (categories.isNotEmpty) categoriesOrder: [...categories.map(uid)],
    for (final path in (folders['kept'] as List?) ?? const [])
      '$folderItem$path': true,
    for (final e in ((folders['places'] as Map?) ?? const {}).entries)
      '$placeItem${e.key}': e.value,
  };
}

Map<String, Object?> _composeLibrary(Items items, DateTime? foldersAt) {
  final categories = _named(items, categoryItem);
  final kept = _named(items, folderItem).keys.toList()..sort();
  final places = _named(items, placeItem);
  return {
    'name': '',
    ..._named(items, fieldItem),
    if (categories.isNotEmpty)
      'categories': [
        for (final uid in _order(items, categoriesOrder))
          if (categories[uid] case final Map<Object?, Object?> c)
            {
              ...c.cast<String, Object?>(),
              'values': [
                for (final v in _order(items, '$valuesOrder$uid'))
                  ?items['$listedItem$uid/$v'],
              ],
            },
      ],
    if (kept.isNotEmpty || places.isNotEmpty || foldersAt != null)
      libraryFoldersKey: {
        'kept': kept,
        'places': places,
        'at': foldersAt?.toUtc().toIso8601String(),
      },
  };
}

Map<String, Object?> _named(Items items, String start) => {
  for (final MapEntry(:key, :value) in items.entries)
    if (key.startsWith(start)) key.substring(start.length): value,
};

List<String> _order(Items items, String name) =>
    ((items[name] as List?) ?? const []).cast<String>();

/// What arrangement [name] of [items] is about: in a score, its links.
Set<String> arrangedBy(String name, Items items) => switch (name) {
  orderItem => {
    for (final k in items.keys)
      if (k.startsWith(entryItem) ||
          k.startsWith(slotItem) ||
          k.startsWith(linkItem))
        k,
  },
  categoriesOrder => {..._named(items, categoryItem).keys},
  _ => {
    ..._named(items, '$listedItem${name.substring(valuesOrder.length)}/').keys,
  },
};
