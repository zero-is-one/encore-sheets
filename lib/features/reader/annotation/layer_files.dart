import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_work.dart';
import '../../share/share_export.dart';
import 'ink/ink_model.dart';
import 'layers/annotation_layer.dart';

/// Shares layer [l]'s ink on this score as a `.encorelayer` file.
Future<void> shareLayer(ScoreInk ink, AnnotationLayer l) async {
  final name = '${safeFileName(l.name)}.encorelayer';
  final bytes = utf8.encode(jsonEncode(ink.exportLayer(l.id, l.name)));
  await AppWork.during(
    () => SharePlus.instance.share(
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
/// file isn't JSON.
Future<Map<String, Object?>?> pickLayerFile(String typeLabel) async {
  final file = await AppWork.during(
    () => openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: typeLabel,
          extensions: const ['encorelayer', 'json'],
          uniformTypeIdentifiers: const ['public.json', 'public.data'],
        ),
      ],
    ),
  );
  if (file == null) return null;
  return (jsonDecode(await file.readAsString()) as Map).cast<String, Object?>();
}
