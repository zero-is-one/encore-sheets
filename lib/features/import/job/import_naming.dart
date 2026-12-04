import '../../../core/library/library_import.dart';
import '../import_options.dart';
import 'import_units.dart';

/// Title and composer for a score from file (or shared image) name [name],
/// by [rule].
({String title, String composer}) nameFromFile(String name, TitleRule rule) {
  switch (rule) {
    case TitleRule.smart:
      final n = scoreNameFromFile(name);
      return (
        title: capitalizeWords(n.title),
        composer: capitalizeWords(n.composer),
      );
    case TitleRule.exact:
      final stem = stemOf(name);
      return (title: stem.isEmpty ? name : stem, composer: '');
  }
}

/// [s] with the first letter of each word upper case ("moonlight sonata"
/// → "Moonlight Sonata"); the rest of each word is left as it is.
String capitalizeWords(String s) => s.replaceAllMapped(
  RegExp(r'(^|[\s\-(])(\p{Ll})', unicode: true),
  (m) => '${m[1]}${m[2]!.toUpperCase()}',
);
