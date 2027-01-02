import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'coming_files.dart';
import 'pick_folder.dart';

const _channel = MethodChannel('encore/file_picker');

/// How many of the files picked last are copied.
final _done = ValueNotifier(0);

/// Asks for a file of [types] with the system's file picker; null when
/// cancelled. See [pickFiles].
Future<XFile?> pickFile(List<XTypeGroup> types, {bool toImport = false}) async {
  final android = await _onAndroid(types, multiple: false, toImport: toImport);
  if (android != null) return (await _whole(android)).firstOrNull;
  final file = await openFile(
    acceptedTypeGroups: types,
    initialDirectory: await PickFolder.last(),
  );
  if (file != null) await PickFolder.remember(file.path);
  return file;
}

/// Asks for files of [types] with the system's file picker; empty when
/// cancelled. It starts where files were last picked, whatever they were for
/// ([PickFolder]).
///
/// On Android this is the app's own (android/…/FilePicker.kt): the plugin's
/// renames a file by what Android takes its type to be, which is "bin" for
/// music files, and reads it whole into memory.
Future<List<XFile>> pickFiles(List<XTypeGroup> types) async {
  final android = await _onAndroid(types, multiple: true, toImport: false);
  if (android != null) return _whole(android);
  return _elsewhere(types);
}

/// [pickFiles] for an import: as soon as they're picked, while Android may
/// still be copying them (elsewhere they're here by then). The picker starts
/// where files were last picked, or in [initialDirectory] where the platform
/// allows it: a place asked for by name, which isn't remembered. When Android
/// closed the app behind the picker, the files come in as shared ones do.
Future<ComingFiles> pickFilesToImport(
  List<XTypeGroup> types, {
  String? initialDirectory,
}) async =>
    await _onAndroid(types, multiple: true, toImport: true) ??
    ComingFiles.ready(await _elsewhere(types, initialDirectory));

/// Files picked with the plugin's picker.
Future<List<XFile>> _elsewhere(
  List<XTypeGroup> types, [
  String? initialDirectory,
]) async {
  final files = await openFiles(
    acceptedTypeGroups: types,
    initialDirectory: initialDirectory ?? await PickFolder.last(),
  );
  if (initialDirectory == null && files.isNotEmpty) {
    await PickFolder.remember(files.first.path);
  }
  return files;
}

/// All of [coming]; throws when one couldn't be read.
Future<List<XFile>> _whole(ComingFiles coming) async {
  final files = await coming.files ?? const <XFile?>[];
  if (files.contains(null)) throw PlatformException(code: 'read');
  return files.nonNulls.toList();
}

/// The files picked on Android; null elsewhere, and in a window without
/// this picker.
Future<ComingFiles?> _onAndroid(
  List<XTypeGroup> types, {
  required bool multiple,
  required bool toImport,
}) async {
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    _done.value = 0;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress') _done.value = call.arguments as int;
    });
    final names = await _channel.invokeListMethod<String>('pick', {
      'mimeTypes': [for (final t in types) ...?t.mimeTypes],
      'extensions': [for (final t in types) ...?t.extensions],
      'multiple': multiple,
      'toImport': toImport,
    });
    return names == null
        ? ComingFiles.ready(const [])
        : ComingFiles.from(_channel, names, _done);
  } on MissingPluginException {
    return null;
  }
}
