import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/known_problem.dart';

/// A file or folder in a sync folder. [path] is relative to the folder
/// ("scores/Clair de Lune (3f2a91c0).pdf"), with `/` between names.
class DriveItem {
  const DriveItem({
    required this.path,
    this.size = 0,
    this.modified,
    this.rev = '',
    this.folder = false,
    this.id = '',
  });

  final String path;
  final int size;
  final DateTime? modified;

  /// The service's version tag for the file (an ETag or revision): it
  /// changes whenever the file does.
  final String rev;
  final bool folder;

  /// What the service knows it by, where several may have the same [path]
  /// (Google Drive); '' elsewhere.
  final String id;

  String get name => path.split('/').last;
}

/// What a write found when the file wasn't as expected: another device
/// changed it since it was read.
class DriveConflict implements Exception {
  const DriveConflict(this.path);

  final String path;

  @override
  String toString() => 'DriveConflict: $path';
}

/// Why a cloud folder request failed.
enum DriveProblem {
  /// Not signed in, or the sign-in expired and couldn't be renewed.
  auth,

  /// The service is out of space.
  full,

  /// The folder isn't there any more.
  missingFolder,

  /// The folder couldn't be made.
  cantMakeFolder,

  /// The service can't be reached.
  unreachable,

  /// The service answered with an error ([DriveError.status]).
  status,
}

class DriveError implements KnownProblem {
  const DriveError(this.problem, {this.status, this.detail = ''});

  final DriveProblem problem;
  final int? status;
  final String detail;

  @override
  String toString() =>
      'DriveError: ${problem.name}${status == null ? '' : ' ($status)'}'
      '${detail.isEmpty ? '' : ' $detail'}';
}

/// [r], its body failing as [DriveProblem.unreachable] when the connection
/// is lost while it's read.
http.StreamedResponse offlineWhenLost(http.StreamedResponse r) =>
    http.StreamedResponse(
      r.stream.handleError(
        (Object e) => throw DriveError(DriveProblem.unreachable, detail: '$e'),
        test: (e) =>
            e is IOException ||
            e is TimeoutException ||
            e is http.ClientException,
      ),
      r.statusCode,
      contentLength: r.contentLength,
      request: r.request,
      headers: r.headers,
      isRedirect: r.isRedirect,
      persistentConnection: r.persistentConnection,
      reasonPhrase: r.reasonPhrase,
    );

/// One folder on a cloud service, read and written by sync. Every path is
/// relative to that folder; folders on the way are made as needed.
/// Implementations retry a failed request a few times before throwing a
/// [DriveError].
abstract class SyncDrive {
  /// Whether the service shows sync files it didn't write itself (Google
  /// Drive's limited access doesn't): "Check for changed files" and
  /// "Search for new files" need it.
  bool get seesAllFiles => true;

  /// Whether names that differ only in capitals are the same file.
  bool get ignoresCase => false;

  /// Makes the folder if it isn't there. True when it was made.
  Future<bool> prepare();

  /// Every file under the folder (not folders), at any depth.
  Future<List<DriveItem>> listAll();

  /// The file at [path], or null if there's none.
  Future<DriveItem?> stat(String path);

  /// The file at [path] and its rev, or null if there's none.
  Future<({Uint8List bytes, String rev})?> read(String path);

  /// Writes [path] into [dest] (streamed).
  Future<void> download(String path, File dest);

  /// Writes [bytes] to [path]. With [ifRev] the write only happens if the
  /// file is still at that rev ('' : only if there's no file yet);
  /// otherwise it throws [DriveConflict]. Returns the new rev.
  Future<String> write(String path, Uint8List bytes, {String? ifRev});

  /// Uploads [source] to [path] (streamed where the service allows),
  /// replacing any file there. Returns the new rev.
  Future<String> upload(String path, File source);

  Future<void> delete(String path);

  /// Deletes [item], as [stat] told: another file that has its path now
  /// stays, where the service can tell ([DriveItem.id]).
  Future<void> deleteItem(DriveItem item) => delete(item.path);

  /// Deletes every file at [path]: a service that keeps several of one name
  /// (Google Drive) has a file twice when the answer to it was lost and it
  /// was sent again. Only for names that say what's in them: another file
  /// may have the same name.
  Future<void> deleteAll(String path) => delete(path);

  /// Renames or moves [from] to [to], over a file there, unless that may be
  /// anyone's ([DriveConflict], on Google Drive).
  Future<void> move(String from, String to);
}
