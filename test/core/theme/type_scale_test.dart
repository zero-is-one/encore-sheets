import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UI text sizes come from the type scale (TextSize.caption … .hero in
/// lib/core/theme/encore_theme.dart), not from a pixel size picked per
/// screen. Sizes worked out from a zoom or a box (`12 * scale`) are fine:
/// they draw on the page, not in the interface.
void main() {
  test('EncoreText calls take sizes from TextSize', () {
    final call = RegExp(r'EncoreText\.(sans|serif|label)\(');
    final literal = RegExp(r'^[0-9.]+$');
    final choice = RegExp(r'^[^?]+\?\s*[0-9.]+\s*:\s*[0-9.]+$');
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\', '/');
      if (path.startsWith('lib/core/theme/')) continue;
      final text = file.readAsStringSync();
      for (final m in call.allMatches(text)) {
        final args = _args(text, m.end);
        final size = RegExp(r'(?<![\w.])size:\s*([^,\n)]+)').firstMatch(args);
        if (size == null) continue;
        final expr = size.group(1)!.trim();
        if (literal.hasMatch(expr) || choice.hasMatch(expr)) {
          final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
          offenders.add('$path:$line  size: $expr');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Use a TextSize role (caption, footnote, callout, body …)',
    );
  });
}

/// The text between the call's parentheses, starting at [from].
String _args(String text, int from) {
  var depth = 1;
  var i = from;
  while (depth > 0 && i < text.length) {
    final c = text[i];
    if (c == '(') depth++;
    if (c == ')') depth--;
    i++;
  }
  return text.substring(from, i - 1);
}
