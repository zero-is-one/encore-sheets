import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/library/library_import.dart';
import '../../core/sample_data/sample_library.dart';
import '../share/score_package.dart';
import 'templates.dart';

const _pdf = XTypeGroup(
  label: 'PDF',
  extensions: ['pdf'],
  mimeTypes: ['application/pdf'],
  uniformTypeIdentifiers: ['com.adobe.pdf'],
);

const _packages = XTypeGroup(
  label: 'Encore score or setlist',
  extensions: ['encorescore', 'encoresetlist'],
  mimeTypes: ['application/zip', 'application/octet-stream'],
  uniformTypeIdentifiers: ['public.zip-archive', 'public.data'],
);

const _images = XTypeGroup(
  label: 'Images',
  extensions: ['jpg', 'jpeg', 'png'],
  mimeTypes: ['image/jpeg', 'image/png'],
  uniformTypeIdentifiers: ['public.jpeg', 'public.png'],
);

/// Asks for PDFs or images and imports them: each PDF becomes a score, and
/// the images picked together become one score, a page each. Returns the
/// new scores (empty when cancelled).
Future<List<Score>> importFromFiles() async {
  final files = await openFiles(
    acceptedTypeGroups: const [_pdf, _images, _packages],
  );
  return importPicked(files);
}

/// Imports already-picked [files] (also used for drag and drop).
Future<List<Score>> importPicked(List<XFile> files) async {
  final library = Library.shared;
  final added = <Score>[];
  final images = <Uint8List>[];
  String? imageName;
  for (final f in files) {
    final name = f.name;
    final lower = name.toLowerCase();
    if (lower.endsWith('.encorescore') || lower.endsWith('.encoresetlist')) {
      added.addAll(await importPackage(await f.readAsBytes()));
    } else if (lower.endsWith('.pdf')) {
      added.add(await library.importPdf(await f.readAsBytes(), fileName: name));
    } else if (RegExp(r'\.(jpe?g|png)$').hasMatch(lower)) {
      images.add(await f.readAsBytes());
      imageName ??= scoreNameFromFile(name).title;
    }
  }
  if (images.isNotEmpty) {
    added.add(await library.importImages(images, title: imageName ?? 'Images'));
  }
  return added;
}

/// Makes a new score from blank template [t].
Future<Score> createFromTemplate(ScoreTemplate t) async =>
    Library.shared.importPdf(await templatePdf(t), fileName: '${t.label}.pdf');

/// Opens the IMSLP public-domain library in the browser; download a PDF
/// there and import it with From Files.
Future<bool> openCatalog() => launchUrl(
  Uri.parse('https://imslp.org/wiki/Main_Page'),
  mode: LaunchMode.externalApplication,
);
