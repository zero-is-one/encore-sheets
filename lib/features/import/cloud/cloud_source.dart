import '../../../core/library/pdf_sources.dart';
import '../job/import_units.dart';
import 'cloud_accounts.dart';
import 'cloud_drive.dart';
import 'cloud_service.dart';

/// Where [file] in [account] is, for the score made from it. Only a PDF
/// can be looked up again: the score's own PDF is made from other files.
PdfSource cloudSource(
  CloudAccount account,
  CloudEntry file, {
  String folder = '',
}) => PdfSource(
  origin: PdfOrigin.cloud,
  name: file.name,
  from: account.service.name,
  folder: folder,
  account: account.id,
  file: ImportKind.of(file.name) == ImportKind.pdf ? file.id : '',
  size: file.size,
  modified: file.modified,
);

/// The connected account [source]'s file can be looked up in; null when
/// there's none (another kind of source, or the account was disconnected).
CloudAccount? accountOf(PdfSource? source) =>
    source == null || source.account.isEmpty || source.file.isEmpty
    ? null
    : CloudAccounts.shared.byId(source.account);

/// What looking up a score's cloud file found.
sealed class CloudCheck {
  const CloudCheck();
}

/// The score has the newest copy.
class CloudUpToDate extends CloudCheck {
  const CloudUpToDate();
}

/// The file isn't in the account any more.
class CloudGone extends CloudCheck {
  const CloudGone();
}

/// [file] changed since the score's copy was downloaded; [drive] has it.
class CloudNewer extends CloudCheck {
  const CloudNewer(this.file, this.drive);

  final CloudEntry file;
  final CloudDrive drive;
}

/// Asks [account] whether [source]'s file has changed since it was
/// downloaded. Throws a [CloudError].
Future<CloudCheck> checkCloudCopy(
  CloudAccount account,
  PdfSource source, {
  CloudDrive? drive,
}) async {
  final d = drive ?? await CloudDrive.open(account);
  final now = await d.latest(CloudEntry(id: source.file, name: source.name));
  if (now == null) return const CloudGone();
  return _changed(source, now) ? CloudNewer(now, d) : const CloudUpToDate();
}

bool _changed(PdfSource had, CloudEntry now) {
  if ((had.modified, now.modified) case (final before?, final after?)) {
    return after.isAfter(before);
  }
  return had.size != null && now.size != null && had.size != now.size;
}
