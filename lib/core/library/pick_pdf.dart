import 'package:file_selector/file_selector.dart';

import '../app_work.dart';

/// PDFs, in the system's file picker.
const pdfFileType = XTypeGroup(
  label: 'PDF',
  extensions: ['pdf'],
  mimeTypes: ['application/pdf'],
  uniformTypeIdentifiers: ['com.adobe.pdf'],
);

/// Asks for one PDF with the system's file picker; null when cancelled.
Future<XFile?> pickPdf() =>
    AppWork.during(() => openFile(acceptedTypeGroups: const [pdfFileType]));
