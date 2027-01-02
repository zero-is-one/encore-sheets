import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/library/coming_files.dart';

/// Files another app or the system handed over: [files] ready to read, and
/// how many couldn't be read ([failed]).
typedef IncomingBatch = ({List<XFile> files, int failed});

/// The native side of files sent to the app ("encore/incoming_files"):
/// opened with it, shared to it, or dropped on its window. Each platform
/// keeps what arrives until it's taken, so nothing is lost while the app
/// starts:
///
/// - Android: `IncomingFilesActivity.kt` (VIEW, SEND, SEND_MULTIPLE) and
///   `IncomingDrop.kt`
/// - iPad: `ios/Runner/IncomingFiles.swift`, and the share extension
/// - macOS: `macos/Runner/IncomingFiles.swift`
/// - Windows: `incoming_files.cpp`
///
/// Only the main window's engine has the channel; elsewhere nothing ever
/// arrives.
class IncomingFiles {
  IncomingFiles._();

  static final shared = IncomingFiles._();

  static const _channel = MethodChannel('encore/incoming_files');

  /// Files are being dragged over the window from another app.
  final ValueNotifier<bool> dragging = ValueNotifier(false);

  /// How many of the files from [takeComing] are copied.
  final _done = ValueNotifier(0);

  /// Calls [onArrived] whenever there is something to [take].
  void listen(VoidCallback onArrived) =>
      _channel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'arrived':
            onArrived();
          case 'progress':
            _done.value = call.arguments as int;
          case 'dragging':
            dragging.value = call.arguments == true;
        }
      });

  void stop() => _channel.setMethodCallHandler(null);

  /// Files sent together that are still being copied, if there are any:
  /// Android, where a cloud app may have to download them first.
  Future<ComingFiles?> takeComing() async {
    _done.value = 0;
    try {
      final names = await _channel.invokeListMethod<String>('takeComing');
      return names == null ? null : ComingFiles.from(_channel, names, _done);
    } on MissingPluginException {
      return null;
    }
  }

  /// What has arrived since the last call. A folder counts as unreadable.
  Future<IncomingBatch> take() async {
    final Map<String, Object?>? got;
    try {
      got = await _channel.invokeMapMethod<String, Object?>('take');
    } on MissingPluginException {
      return (files: const <XFile>[], failed: 0);
    }
    var failed = got?['failed'] as int? ?? 0;
    final files = <XFile>[];
    for (final path in (got?['files'] as List? ?? const []).cast<String>()) {
      if (FileSystemEntity.isFileSync(path)) {
        files.add(XFile(path));
      } else {
        failed++;
      }
    }
    return (files: files, failed: failed);
  }

  /// [files] are imported: where the platform made copies of them, the
  /// copies go. Never touches the user's own files.
  Future<void> done(List<XFile> files) async {
    if (files.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('done', [
        for (final f in files) f.path,
      ]);
    } on MissingPluginException {
      // No copies to remove.
    }
  }
}
