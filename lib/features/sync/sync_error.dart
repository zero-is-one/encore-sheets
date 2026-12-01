import '../../core/l10n/l10n.dart';

/// Why a sync (or Test connection) failed, for a message the user reads.
enum SyncProblem {
  noServer,
  badLogin,
  folderNotMade,
  serverAnswered,
  readFailed,
  uploadFailed,
  pdfFolderNotMade,
  newerVersion,
  missingPdf,
  badCode,
  noDevice,
  peerBusy,
  peerRefused,
  peerNoPdf,
  peerLeft,
}

/// A sync failure the UI explains in the user's language ([message]).
class SyncError implements Exception {
  const SyncError(this.problem, {this.status, this.name});

  final SyncProblem problem;

  /// The HTTP status the server answered, if any.
  final int? status;

  /// The file or score uid it concerns, if any.
  final String? name;

  String message(AppLocalizations l10n) {
    final st = '${status ?? ''}';
    final n = name ?? '';
    return switch (problem) {
      SyncProblem.noServer => l10n.syncErrNoServer,
      SyncProblem.badLogin => l10n.syncErrBadLogin,
      SyncProblem.folderNotMade => l10n.syncErrFolderNotMade(st),
      SyncProblem.serverAnswered => l10n.syncErrServerAnswered(st),
      SyncProblem.readFailed => l10n.syncErrReadFailed(n, st),
      SyncProblem.uploadFailed => l10n.syncErrUploadFailed(n, st),
      SyncProblem.pdfFolderNotMade => l10n.syncErrPdfFolderNotMade(st),
      SyncProblem.newerVersion => l10n.syncErrNewerVersion,
      SyncProblem.missingPdf => l10n.syncErrMissingPdf(n),
      SyncProblem.badCode => l10n.syncErrBadCode,
      SyncProblem.noDevice => l10n.syncErrNoDevice,
      SyncProblem.peerBusy => l10n.syncErrPeerBusy,
      SyncProblem.peerRefused => l10n.syncErrPeerRefused,
      SyncProblem.peerNoPdf => l10n.syncErrPeerNoPdf(n),
      SyncProblem.peerLeft => l10n.syncErrPeerLeft,
    };
  }

  @override
  String toString() =>
      'SyncError: ${problem.name}'
      '${status == null ? '' : ' ($status)'}'
      '${name == null ? '' : ' $name'}';
}

/// The text for anything a sync threw: a [SyncError] in the user's
/// language, anything else as its message without the exception's type.
String syncErrorText(AppLocalizations l10n, Object e) => e is SyncError
    ? e.message(l10n)
    : '$e'
          .replaceFirst(RegExp(r'^\w*Exception: '), '')
          .replaceFirst(RegExp(r', errno = .*$'), '');
