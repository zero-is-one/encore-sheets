import 'dart:convert';
import 'dart:ui';

import '../../core/l10n/l10n.dart';

const _esc = HtmlEscape();

/// These pages are in English.
final _l10n = lookupAppLocalizations(const Locale('en'));

const _style = '''
<style>
  body { font-family: system-ui, sans-serif; background: #17161a; color: #eee;
    display: flex; justify-content: center; padding: 48px 16px; }
  main { max-width: 380px; width: 100%; }
  h1 { font-size: 20px; font-weight: 600; }
  p { color: #aaa; line-height: 1.45; font-size: 14px; }
  input[type=text] { width: 100%; box-sizing: border-box; font-size: 22px;
    letter-spacing: 2px; padding: 10px 12px; border-radius: 10px;
    border: 1px solid #444; background: #222; color: #fff;
    text-transform: uppercase; }
  button { margin-top: 14px; width: 100%; padding: 11px; font-size: 15px;
    border: 0; border-radius: 10px; background: #e0a43a; color: #17161a;
    font-weight: 600; }
  .error { color: #f08a7a; }
</style>''';

String _page(String title, String body) =>
    '<!doctype html><html><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width, initial-scale=1">'
    '<title>${_esc.convert(title)}</title>$_style</head>'
    '<body><main>$body</main></body></html>';

/// The browser page where the user types the connection code to let an
/// assistant in. [params] are the authorization request's, sent back with
/// the code. [client] is what the app asking calls itself, which nothing
/// vouches for.
String codePage(Map<String, String> params, {String? client, String? error}) {
  var name = (client ?? '').trim();
  if (name.length > 80) name = '${name.substring(0, 80)}…';
  final who = name.isEmpty
      ? 'An app that doesn’t give its name'
      : 'An app that calls itself “${_esc.convert(name)}”';
  final hidden = [
    for (final e in params.entries)
      if (e.key != 'code')
        '<input type="hidden" name="${_esc.convert(e.key)}" '
            'value="${_esc.convert(e.value)}">',
  ].join();
  return _page(
    'Connect to Encore Sheets',
    '<h1>Connect to Encore Sheets</h1>'
        '<p>$who asks to connect. Only let it in if you started this.</p>'
        '<p>Enter the connection code shown in Encore Sheets › Tools › '
        'Connect an AI.</p>'
        '<p>${_esc.convert(_l10n.settingsAiAbout)}</p>'
        '${error == null ? '' : '<p class="error">${_esc.convert(error)}</p>'}'
        '<form method="post" action="/authorize">$hidden'
        '<input type="text" name="code" placeholder="123 456" '
        'inputmode="numeric" autocomplete="one-time-code" autofocus required>'
        '<button type="submit">Connect</button></form>',
  );
}

String errorPage(String message) => _page(
  'Encore Sheets',
  '<h1>Encore Sheets</h1><p class="error">${_esc.convert(message)}</p>',
);
