import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../known_problem.dart';
import '../storage/disk_space.dart';
import 'l10n.dart';

/// [e] in plain words, with what to do next: for messages that would
/// otherwise show an exception's raw text. Unknown errors get a generic
/// line; [technicalError] keeps the raw text for a "Technical details"
/// disclosure.
String friendlyError(AppLocalizations l10n, Object e) => switch (e) {
  _ when isStorageFull(e) => l10n.errorDiskFull,
  PathNotFoundException() => l10n.errorFileMissing,
  PathAccessException() => l10n.errorFileNoAccess,
  FileSystemException() => _fileProblem(l10n, e),
  SocketException() ||
  HttpException() ||
  HandshakeException() ||
  http.ClientException() ||
  TimeoutException() => l10n.errorOffline,
  FormatException() => l10n.errorBadFormat,
  BackupTooNew() => l10n.cloudRestoreTooNew,
  LibraryGone() => l10n.errorLibraryReplaced,
  PlatformException(:final code, :final message)
      when _deniedWord.hasMatch('$code ${message ?? ''}') =>
    l10n.errorPermissionOff,
  _ => l10n.errorUnknown,
};

/// Whether [e] is likely a bug, so a report of it helps: not a full disk,
/// a lost connection, a damaged file or another [KnownProblem].
bool isUnexpected(Object e) =>
    e is! KnownProblem && friendlyError(_english, e) == _english.errorUnknown;

final _english = lookupAppLocalizations(const Locale('en'));

/// [e]'s raw text without the exception class name in front, for
/// "Technical details".
String technicalError(Object e) =>
    '$e'.replaceFirst(RegExp(r'^\w*(Exception|Error): '), '');

final _deniedWord = RegExp(r'permission|denied|access', caseSensitive: false);

String _fileProblem(AppLocalizations l10n, FileSystemException e) {
  final code = e.osError?.errorCode;
  if (Platform.isWindows) {
    return switch (code) {
      2 || 3 => l10n.errorFileMissing,
      5 => l10n.errorFileNoAccess,
      32 || 33 => l10n.errorFileInUse,
      // The ERROR_CLOUD_FILE_* range: a OneDrive (etc.) placeholder that
      // couldn't be fetched.
      final c? when c >= 358 && c <= 400 || c == 426 => l10n.errorFileInCloud,
      _ => l10n.errorFileOther,
    };
  }
  return switch (code) {
    2 => l10n.errorFileMissing,
    1 || 13 => l10n.errorFileNoAccess,
    16 || 26 => l10n.errorFileInUse,
    // EDEADLK on Apple: an iCloud file that isn't downloaded yet.
    11 when Platform.isMacOS || Platform.isIOS => l10n.errorFileInCloud,
    _ => l10n.errorFileOther,
  };
}
