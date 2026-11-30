# Encore Sheets

Flutter app: digital sheet music reader and library manager. Tablet-first
(Android, iPad), plus macOS and Windows desktop. Product scope and open
decisions live in `docs/SPEC.md` — check it before building a feature, and
don't settle a `DECIDE` item without asking.

## Commands

The Flutter version is pinned in `.fvmrc`. Always go through FVM, never a
global `flutter`:

- `fvm flutter pub get`
- `fvm flutter analyze` — must be clean
- `fvm flutter test`
- `fvm flutter run -d windows`

## Seeing changes on the test tablet

One Android tablet is attached over USB and shared by every session.

- `.\tool\tablet.ps1` builds this checkout's debug app, installs it, launches it,
  and saves a screenshot to `build\tablet\<slot>.png`. **Read that screenshot
  to check UI work yourself.** Rebuilds take about 30 seconds.
- Each checkout installs its own copy, keyed by a *slot* (default: the git
  branch). The tablet shows it as "Encore (<slot>)", with package
  `com.encoresheets.encore_sheets.dev.<slot>`, so sessions never overwrite each
  other. Pass `-Slot name` to override it.
- `.\tool\tablet.ps1 -Screenshot` takes a screenshot only (for example, after the
  user has navigated somewhere).
- `.\tool\tablet.ps1 -Run` is the user's interactive hot-reload loop
  (`r` reload, `R` restart). Agents shouldn't use it: it needs a live terminal.
- Don't uninstall other slots' apps, and don't touch packages that aren't
  `com.encoresheets.encore_sheets.dev.*`.
- Release builds keep the real app ID `com.encoresheets.encore_sheets`.

## Machine setup (once per machine)

1. JDK 17+: `winget install Microsoft.OpenJDK.17`, then set the user
   `JAVA_HOME` to it.
2. FVM: unzip the release from github.com/btwld/fvm into
   `%LOCALAPPDATA%\Programs\fvm` and add that folder to PATH. Then run
   `fvm install` in this repo.
3. Android SDK: unzip the Android command-line tools to
   `C:\Android\Sdk\cmdline-tools\latest`, set the user `ANDROID_HOME=C:\Android\Sdk`,
   add `C:\Android\Sdk\platform-tools` to PATH, and run
   `.\tool\setup-android.ps1`. Keep the SDK out of `AppData`: the Claude
   desktop app's shells see a virtualized copy of it.
4. `fvm flutter config --android-sdk C:\Android\Sdk --jdk-dir <JDK path>`
5. On the tablet, turn on Developer options and USB debugging, plug it in, and
   accept the prompt.

## Conventions

- Feature-first layout under `lib/`: `lib/features/<feature>/` (e.g. `library`,
  `reader`, `import`, `annotations`), shared code in `lib/core/`.
- Strict analyzer settings (see `analysis_options.yaml`); single quotes,
  trailing commas, `final` locals.
- Every layout must work on tablet portrait, tablet landscape, and resizable
  desktop windows. Page turns must work by touch, pedal, and keyboard.
- Tests mirror `lib/` under `test/`.
- Keep files under ~300 lines. When a file would grow past that, split it
  first: move widgets into their own files, and logic into `lib/core/` or
  the feature's own subfolders.
