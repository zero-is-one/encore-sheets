import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import 'library_tools.dart';
import 'tool_kit.dart';

/// An overview of the whole library in one call: what's there, what's
/// most common, and which details are missing.
abstract final class SummaryTools {
  static final all = [
    McpTool(
      name: 'library_summary',
      title: 'Library summary',
      description:
          'An overview of the library: how many scores, setlists and '
          'pages, total playing time of the scores with a length set, the '
          'most common composers, genres and tags, and how many scores '
          'lack a composer, genre, key or length. A good first call.',
      readOnly: true,
      run: (_, _) => _summary(),
    ),
  ];

  static Map<String, Object?> _summary() {
    final library = Library.shared;
    final scores = library.scores;
    final own = scores.where((s) => !s.isItem).toList();
    int count(bool Function(Score) test) => scores.where(test).length;
    List<Map<String, Object?>> top(String field) =>
        LibraryTools.valueCounts(field).take(10).toList();
    return {
      'scores': own.length,
      'pieces_inside_books': scores.length - own.length,
      'setlists': library.setlists.length,
      if (!library.hasOneLibrary)
        'libraries': [for (final l in library.libraries) libraryName(l)],
      'pages': own.fold<int>(0, (sum, s) => sum + s.pages),
      'playing_hours':
          (scores.fold<int>(0, (sum, s) => sum + (s.seconds ?? 0)) / 360)
              .round() /
          10,
      'top_composers': top('composer'),
      'top_genres': top('genre'),
      'top_tags': top('tag'),
      'categories': [
        for (final l in library.libraries)
          for (final c in l.categories) c.name,
      ],
      'missing': {
        'composer': count((s) => s.composer.isEmpty),
        'genre': count((s) => s.era.isEmpty),
        'key': count((s) => s.keySignature.isEmpty),
        'length': count((s) => s.seconds == null),
        'tags': count((s) => s.tags.isEmpty),
      },
      'rated': count((s) => s.rating > 0),
      'annotated': count((s) => s.annotated),
      'never_opened': count((s) => s.openedAt == null),
    };
  }
}
