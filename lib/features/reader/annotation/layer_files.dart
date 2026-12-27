import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_work.dart';
import '../../../core/library/library.dart';
import '../../../core/system_share.dart';
import '../../share/share_export.dart';
import 'ink/ink_model.dart';
import 'layers/annotation_layer.dart';

/// Shares layer [l]'s ink on this score as a `.encorelayer` file.
Future<void> shareLayer(ScoreInk ink, AnnotationLayer l) async {
  final name = '${safeFileName(l.name)}.encorelayer';
  final s = Library.shared.tryById(ink.id);
  // A piece keeps ink for pages of its book it no longer shows.
  final pages = s != null && s.isItem ? s.pages : null;
  final bytes = utf8.encode(
    jsonEncode(ink.exportLayer(l.id, l.name, pages: pages)),
  );
  await AppWork.during(
    () => systemShare(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(bytes),
            name: name,
            mimeType: 'application/json',
          ),
        ],
        fileNameOverrides: [name],
      ),
    ),
  );
}

/// Asks for a `.encorelayer` file and reads it; null when cancelled.
/// [typeLabel] names the file type in the open dialog. Throws when the
/// file isn't one.
Future<Map<String, Object?>?> pickLayerFile(String typeLabel) async {
  final file = await AppWork.during(
    () => openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: typeLabel,
          extensions: const ['encorelayer', 'json'],
          // Android goes by these, and knows no type for the app's own files.
          mimeTypes: const ['application/json', 'application/octet-stream'],
          uniformTypeIdentifiers: const ['public.json', 'public.data'],
        ),
      ],
    ),
  );
  if (file == null) return null;
  final json = jsonDecode(await file.readAsString());
  if (json is! Map || json['pages'] is! Map) {
    throw const FormatException('Not a layer file');
  }
  return json.cast<String, Object?>();
}
