// Writes the home screen widget's native texts from the app's ARB files.
//
//   fvm dart tool/l10n/build_widget_strings.dart
//
// The app sends the widget nearly all its text (recent_summary.dart). What
// the system shows by itself, in the device's widget picker and before the
// app has run, must be in native files:
//
//   android/app/src/main/res/values*/widget_strings.xml
//   ios/SetlistWidget/Localizable.xcstrings
//
// Run it after changing or translating a string in [_strings], and commit
// what it writes. A text a language lacks shows in English.
import 'dart:convert';
import 'dart:io';

/// ARB key → name in the native files.
const _strings = {
  'widgetRecentName': 'widget_recent_name',
  'widgetRecentDescription': 'widget_recent_description',
  'widgetRecentNone': 'widget_recent_none',
  'searchRecentScores': 'widget_recent_scores',
  'searchRecentSetlists': 'widget_recent_setlists',
};

const _res = 'android/app/src/main/res';
const _note =
    'Written by tool/l10n/build_widget_strings.dart from lib/l10n: '
    "don't edit.";

void main() {
  final languages = <String, Map<String, String>>{};
  final arbs = Directory('lib/l10n').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in arbs) {
    final code = RegExp(r'app_(\w+)\.arb$').firstMatch(file.path)?[1];
    if (code == null) continue;
    final arb = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    languages[code] = {
      for (final e in _strings.entries)
        if (arb[e.key] case final String text) e.value: text,
    };
  }
  for (final MapEntry(key: code, value: texts) in languages.entries) {
    // Android still files Hebrew under its old code.
    final folder = switch (code) {
      'en' => 'values',
      'he' => 'values-iw',
      _ => 'values-$code',
    };
    final file = File('$_res/$folder/widget_strings.xml');
    if (texts.isEmpty) {
      if (file.existsSync()) file.deleteSync();
      continue;
    }
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(_android(texts));
  }
  File('ios/SetlistWidget/Localizable.xcstrings')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(_apple(languages));
}

String _android(Map<String, String> texts) {
  String escaped(String s) =>
      const HtmlEscape(HtmlEscapeMode.element)
          .convert(s.replaceAll(r'\', r'\\'))
          .replaceAll("'", r"\'")
          .replaceAll('"', r'\"');
  return [
    '<?xml version="1.0" encoding="utf-8"?>',
    '<!-- $_note -->',
    '<resources>',
    for (final e in texts.entries)
      '    <string name="${e.key}">${escaped(e.value)}</string>',
    '</resources>',
    '',
  ].join('\n');
}

String _apple(Map<String, Map<String, String>> languages) {
  final catalog = {
    'sourceLanguage': 'en',
    'strings': {
      for (final name in _strings.values)
        name: {
          'comment': _note,
          'extractionState': 'manual',
          'localizations': {
            for (final e in languages.entries)
              if (e.value[name] case final text?)
                e.key: {
                  'stringUnit': {'state': 'translated', 'value': text},
                },
          },
        },
    },
    'version': '1.0',
  };
  return '${const JsonEncoder.withIndent('  ').convert(catalog)}\n';
}
