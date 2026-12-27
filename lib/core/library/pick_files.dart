import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('encore/file_picker');

/// Asks for a file of [types] with the system's file picker; null when
/// cancelled. See [pickFiles].
Future<XFile?> pickFile(List<XTypeGroup> types, {bool toImport = false}) async {
  final android = await _onAndroid(types, multiple: false, toImport: toImport);
  if (android != null) return android.firstOrNull;
  return openFile(acceptedTypeGroups: types);
}

/// Asks for files of [types] with the system's file picker, which starts in
/// [initialDirectory] where the platform allows it; empty when cancelled.
///
/// On Android this is the app's own (android/…/FilePicker.kt): the plugin's
/// renames a file by what Android takes its type to be, which is "bin" for
/// music files, and reads it whole into memory. [toImport]: when Android
/// closed the app behind the picker, the files come in as shared ones do.
Future<List<XFile>> pickFiles(
  List<XTypeGroup> types, {
  String? initialDirectory,
  bool toImport = false,
}) async =>
    await _onAndroid(types, multiple: true, toImport: toImport) ??
    await openFiles(
      acceptedTypeGroups: types,
      initialDirectory: initialDirectory,
    );

/// The files picked on Android; null elsewhere, and in a window without
/// this picker.
Future<List<XFile>?> _onAndroid(
  List<XTypeGroup> types, {
  required bool multiple,
  required bool toImport,
}) async {
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final paths = await _channel.invokeListMethod<String>('pick', {
      'mimeTypes': [for (final t in types) ...?t.mimeTypes],
      'extensions': [for (final t in types) ...?t.extensions],
      'multiple': multiple,
      'toImport': toImport,
    });
    return [for (final p in paths ?? const <String>[]) XFile(p)];
  } on MissingPluginException {
    return null;
  }
}
