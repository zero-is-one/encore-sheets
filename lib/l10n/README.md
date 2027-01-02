# App strings

Every user-visible string lives in an ARB file here. `app_en.arb` is the
template; `app_<code>.arb` holds each other language (see `appLanguages` in
`lib/core/l10n/app_locale.dart` for the list and codes).

`fvm flutter pub get` (and build, run, test) regenerates
`app_localizations*.dart` from these files. The generated files are not
committed.

## Using a string

```dart
import '../../core/l10n/l10n.dart';

Text(context.l10n.commonCancel);
```

Code without a `BuildContext` takes an `AppLocalizations l10n` argument
(for example `ReaderTool.label(l10n)`).

## Adding a string

1. Add the key to `app_en.arb`, next to related keys, with an `"@key"`
   entry. Its `description` is for translators: say where the text appears
   and what it means. Declare `placeholders` with a type and an example.
2. Reuse `common…` keys for shared words (Cancel, Delete, Save, Next…).
3. Don't translate while building a feature. A key missing from a language
   falls back to English, and the translation pass below fills it in.

## Translating (in batches)

When the user asks, or before a release, one session translates every key
that some language lacks: compare each `app_<code>.arb` with `app_en.arb` and
add the missing keys, following the rules below.
`node tool/l10n/check_translations.mjs --since <last release tag>` lists what
is missing, and the strings whose English changed since that release while
their translation didn't. A release runs it first and stops if any string
isn't translated.

Then run `fvm dart tool/l10n/build_widget_strings.dart`: the home screen
widget's few native texts are written from the ARB files.

Rules for translations: keep placeholders and ICU plural/select structure
as in English (add the plural categories the language needs, always keep
`other`), and never use a bare ASCII `'` — gen_l10n treats it as an escape
character; use ’ instead.

## Tests

Widget tests wrap in `LocalizedApp` (`test/helpers/localized_app.dart`),
which is English, so tests find widgets by their English text. Plain tests
that format dates call `setUpAll(initializeDateFormatting)`.
