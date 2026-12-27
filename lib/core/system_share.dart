import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

const _channel = MethodChannel('dev.fluttercommunity.plus/share');

/// Whether to share as on Windows; what this is running on without it.
@visibleForTesting
bool? shareAsOnWindows;

/// Opens the system's share sheet with [params]. Every share goes through
/// here: on Windows share_plus can't be called as it is.
Future<ShareResult> systemShare(ShareParams params) =>
    shareAsOnWindows ?? (Platform.isWindows && _hasShareSheet)
    ? _shareOnWindows(params)
    : SharePlus.instance.share(params);

/// Windows before 10 1809 has none: share_plus writes an email there.
final bool _hasShareSheet = () {
  final build = RegExp(r'Build (\d+)')
      .firstMatch(Platform.operatingSystemVersion)
      ?.group(1);
  return build == null || int.parse(build) >= 17763;
}();

/// share_plus's Windows side leaves out files whose path has a "/", which
/// its own temporary files and the app's have, without a word. It also
/// keeps what a call doesn't mention from the share before, and its Dart
/// side won't send an empty text or list of files. So the call is made
/// here, with everything in it.
Future<ShareResult> _shareOnWindows(ShareParams params) async {
  final files = params.files ?? const [];
  final paths = <String>[];
  for (final (i, f) in files.indexed) {
    var path = f.path;
    if (path.isEmpty) {
      // A folder each: the name is what the other side sees.
      final temp = await getTemporaryDirectory();
      final dir = await temp.createTemp('share-');
      path = '${dir.path}/${params.fileNameOverrides?[i] ?? f.name}';
      await File(path).writeAsBytes(await f.readAsBytes());
    }
    paths.add(path.replaceAll('/', r'\'));
  }
  final raw = await _channel.invokeMethod<String>('share', {
    'text': params.text ?? '',
    'subject': params.subject ?? '',
    // Windows wants one: without text it would be empty.
    'title':
        params.title ??
        params.subject ??
        (params.text == null && paths.isNotEmpty
            ? paths.first.split(r'\').last
            : ''),
    'uri': params.uri?.toString() ?? '',
    'paths': paths,
    'mimeTypes': [
      for (final f in files) f.mimeType ?? 'application/octet-stream',
    ],
  });
  // It never says what became of it.
  return ShareResult(raw ?? '', ShareResultStatus.unavailable);
}
