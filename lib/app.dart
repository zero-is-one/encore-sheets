import 'package:material_ui/material_ui.dart';

import 'core/sample_data/sample_library.dart';
import 'core/theme/encore_theme.dart';
import 'features/reader/reader_screen.dart';

class EncoreApp extends StatelessWidget {
  const EncoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    // The reader is the home screen: it opens on the active setlist at its
    // current piece. Scores and setlists are browsed from its toolbar.
    final setlist = sampleSetlists.firstWhere((l) => l.active);
    return MaterialApp(
      title: 'Encore Sheets',
      debugShowCheckedModeBanner: false,
      theme: buildEncoreTheme(),
      home: ReaderScreen(
        score: setlist.scores[setlist.position - 1],
        setlist: setlist,
      ),
    );
  }
}
