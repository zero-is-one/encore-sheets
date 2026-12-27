import 'dart:io';
import 'dart:typed_data';

const _new = '.new.tmp';
const _part = '.part.tmp';
const _before = '.before.tmp';

/// Says the file's [_before] is of no use any more, when it couldn't be
/// deleted (another program has it open).
const _done = '.done.tmp';

/// Writes [bytes] in place of [file], which stays as it was when that fails
/// (a full disk) or the app is closed part-way.
///
/// The new file is written beside it, then renamed over it. Windows doesn't
/// rename over a file that's open (a PDF in the reader): it's written over
/// then, with a copy of the old one kept until that's done
/// ([finishReplacing] puts it back). [check], called once the new one is
/// written, throws when it isn't wanted any more.
Future<void> replaceFile(
  File file,
  Uint8List bytes, {
  void Function()? check,
}) async {
  await file.parent.create(recursive: true);
  final made = File('${file.path}$_new');
  try {
    await made.writeAsBytes(bytes, flush: true);
    check?.call();
    try {
      await made.rename(file.path);
    } on FileSystemException {
      if (!file.existsSync()) rethrow;
      return await _writeOver(file, bytes);
    }
    forgetReplaced(file);
  } finally {
    _delete(made);
  }
}

Future<void> _writeOver(File file, Uint8List bytes) async {
  final part = File('${file.path}$_part');
  final before = File('${file.path}$_before');
  final done = File('${file.path}$_done');
  try {
    // Of the last time: gone first, or it would speak for the new one.
    if (done.existsSync()) {
      if (before.existsSync()) await before.delete();
      await done.delete();
    }
    await part.writeAsBytes(await file.readAsBytes(), flush: true);
    await part.rename(before.path);
  } on Object {
    _delete(part);
    rethrow;
  }
  try {
    await file.writeAsBytes(bytes, flush: true);
  } on Object {
    // Left for [finishReplacing] if it can't go back now.
    await file.writeAsBytes(await before.readAsBytes(), flush: true);
    forgetReplaced(file);
    rethrow;
  }
  forgetReplaced(file);
}

/// Deletes the copy of [file] a [replaceFile] kept, also one that failed
/// before: [file] has been replaced or deleted since. Marked to go at a later
/// launch when it can't be now.
void forgetReplaced(File file) {  final before = File('${file.path}$_before');
  _delete(before);
  if (before.existsSync()) {
    File('${file.path}$_done').writeAsBytesSync([1], flush: true);
  }
}

/// Puts back the files in [dir] the app was closed in the middle of writing
/// over, and clears what other stopped [replaceFile]s left (at launch).
Future<void> finishReplacing(Directory dir) async {
  if (!dir.existsSync()) return;
  final old = DateTime.now().subtract(const Duration(days: 1));
  for (final e in await dir.list().toList()) {
    if (e is! File) continue;
    try {
      if (e.path.endsWith(_before)) {
        final path = e.path.substring(0, e.path.length - _before.length);
        final done = File('$path$_done');
        if (done.existsSync()) {
          await e.delete();
          await done.delete();
        } else {
          await e.rename(path);
        }
      } else if (e.path.endsWith(_done)) {
        final path = e.path.substring(0, e.path.length - _done.length);
        if (!File('$path$_before').existsSync()) await e.delete();
      } else if ((e.path.endsWith(_new) || e.path.endsWith(_part)) &&
          e.lastModifiedSync().isBefore(old)) {
        // (Not a new one: it may be on its way now.)
        await e.delete();
      }
    } on FileSystemException {
      // Left for the next launch.
    }
  }
}

void _delete(File f) {
  try {
    if (f.existsSync()) f.deleteSync();
  } on FileSystemException {
    // Left for a later launch.
  }
}
