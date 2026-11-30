import 'package:material_ui/material_ui.dart';

import 'core/theme/encore_theme.dart';
import 'features/library/library_screen.dart';

class EncoreApp extends StatelessWidget {
  const EncoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Encore Sheets',
      debugShowCheckedModeBanner: false,
      theme: buildEncoreTheme(),
      home: const LibraryScreen(),
    );
  }
}
