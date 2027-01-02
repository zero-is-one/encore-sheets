import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_work.dart';

/// Files picked or sent, known by name while they're still on their way to
/// this device: a cloud app downloads each, which takes a while for many.
class ComingFiles {
  ComingFiles({
    required this.names,
    required Future<List<XFile?>?> files,
    required this.cancel,
    ValueListenable<int>? done,
  }) : done = done ?? ValueNotifier(0),
       files = AppWork.during(() => files) {
    this.files.then((_) => _ended = true, onError: (_) => _ended = true);
  }

  /// [files] that are here already.
  ComingFiles.ready(List<XFile> files)
    : this(
        names: [for (final f in files) f.name],
        files: Future.value(files),
        cancel: () {},
      );

  /// The ones [channel]'s native side is copying (android/…/FileCopies.kt).
  /// [done] hears its "progress".
  ComingFiles.from(
    MethodChannel channel,
    List<String> names,
    ValueListenable<int> done,
  ) : this(
        names: names,
        files: channel
            .invokeListMethod<String?>('files')
            .then(
              (paths) => paths == null
                  ? null
                  : [for (final p in paths) p == null ? null : XFile(p)],
            ),
        cancel: () => channel.invokeMethod<void>('cancel').ignore(),
        done: done,
      );

  /// '' for one that can't be read.
  final List<String> names;

  /// How many are here.
  final ValueListenable<int> done;

  /// The files once they're all here, in the order of [names]: null for
  /// each that couldn't be read, and null if [cancel]led.
  final Future<List<XFile?>?> files;

  final VoidCallback cancel;

  bool _ended = false;

  /// Whether [files] has its answer.
  bool get ended => _ended;

  /// Empty files with the names of those that can be read, for what only
  /// goes by their names.
  List<XFile> get named => [
    for (final n in names)
      if (n.isNotEmpty) XFile.fromData(Uint8List(0), name: n, path: n),
  ];
}
