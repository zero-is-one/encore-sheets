import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'pick_folder.dart';

const _channel = MethodChannel('encore/file_picker');

/// Asks for a file of [types] with the system's file picker; null when
/// cancelled. See [pickFiles].
Future<XFile?> pickFile(List<XTypeGroup> types, {bool toImport = false}) async {
  final android = await _onAndroid(types, multiple: false, toImport: toImport);
  if (android != null) return android.firstOrNull;
  final file = await openFile(
    acceptedTypeGroups: types,
    initialDirectory: await PickFolder.last(),
  );
  if (file != null) await PickFolder.remember(file.path);
  return file;
}

/// Asks for files of [types] with the system's file picker; empty when
/// cancelled. It starts where files were last picked, whatever they were for
/// ([PickFolder]), or in [initialDirectory] where the platform allows it:
/// a place asked for by name, which isn't remembered.
///
/// On Android this is the app's own (android/…/FilePicker.kt): the plugin's
/// renames a file by what Android takes its type to be, which is "bin" for
/// music files, and reads it whole into memory. [toImport]: when Android
/// closed the app behind the picker, the files come in as shared ones do.
Future<List<XFile>> pickFiles(
  List<XTypeGroup> types, {
  String? initialDirectory,
  bool toImport = false,
}) async {
  final android = await _onAndroid(types, multiple: true, toImport: toImport);
  if (android != null) return android;
  final files = await openFiles(
    acceptedTypeGroups: types,
    initialDirectory: initialDirectory ?? await PickFolder.last(),
  );
  if (initialDirectory == null && files.isNotEmpty) {
    await PickFolder.remember(files.first.path);
  }
  return files;
}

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
