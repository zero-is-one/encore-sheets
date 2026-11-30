import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/library/library.dart';
import 'core/storage/app_storage.dart';
import 'features/reader/settings/prefs_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await AppStorage.init();
  await Library.load();
  PrefsStore.load();
  runApp(const EncoreApp());
}
