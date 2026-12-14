import '../../core/storage/app_storage.dart';

/// What the print choice remembers between uses (`print_options.json`):
/// whether to print with markings.
abstract final class PrintPrefs {
  static const _doc = 'print_options';

  /// Print with ink, text and stamps; on until first switched off.
  static bool get markings => AppStorage.read(_doc)?['markings'] != false;

  static set markings(bool on) {
    if (on == markings) return;
    AppStorage.write(_doc, {'markings': on});
  }
}
