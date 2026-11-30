import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'present_view.dart';

/// The second screen's own Flutter engine starts here (Android: PresentHost
/// runs it in a Presentation on the external display). It shows the pages
/// the reader sends; see [PresentView].
@pragma('vm:entry-point')
Future<void> presentMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: PresentView()),
  );
}
