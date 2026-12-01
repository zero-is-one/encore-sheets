# Encore Sheets

Flutter app: digital sheet music reader and library manager. Tablet-first
(Android, iPad), plus macOS and Windows desktop.

## Commands

The Flutter version is pinned in `.fvmrc`. Always go through FVM, never a
global `flutter`:

- `fvm flutter pub get`
- `fvm flutter analyze` — must be clean
- `fvm flutter test`
- `fvm flutter run -d windows`

Keep checks fast while iterating. Run the full analyze and test suite only
once, right before a commit (in the background if it's slow). After each
change, run the smallest check that covers it:

- `fvm flutter analyze --no-pub <changed files or folders>`
- `fvm flutter test --no-pub --reporter failures-only <matching test files>`
  (use `--reporter compact` if the pinned Flutter rejects `failures-only`).
  Don't pipe the output through `Select-Object -Last N`: it hides the
  failure details and holds back all output until the run ends.
- Skip tests for UI-only tweaks that have no tests.

## Seeing changes on the test tablet

One Android tablet is attached over USB and shared by every session.

**Only use the tablet when the user asks** ("show it on the tablet", "push it
to the tablet"). By default don't start a watcher, build, install or push:
check work with `fvm flutter analyze` and the tests. Every tablet build costs
minutes and memory, and several sessions building at once crashed the
machine. When the user asks, push the change and leave checking it to them;
don't read screenshots unless they ask for that too. Stop the watcher when
they're done looking.

When the user has asked:

1. Start the watcher as a background command (it runs
   until stopped):
   `.\tool\tablet.ps1 -Watch`
   It keeps `flutter run` alive for this checkout. Every save under `lib/` or
   `assets/` hot-reloads on the tablet in about 1 second. If a reload is
   rejected, it falls back to a hot restart. Changes to `pubspec.yaml` or
   `android/app` trigger a rebuild automatically. Starting takes about 30s
   when nothing native changed since this slot's copy was installed (it
   attaches to that copy instead of building), about 40s for a rebuild, and
   2-3min for a checkout's first build.
2. **After each change**, run `.\tool\tablet.ps1`. It asks the watcher to reload,
   brings this checkout's app to the front, and saves a screenshot to
   `build\tablet\<slot>.png` in about 3 seconds. Read the screenshot.
   - `-Full`: hot restart (about 4s), which resets app state. Use it when
     `initState`, `main()` or global state changed.
   - `-Screenshot`: screenshot only.
   - With no watcher running, it does a full build and install instead (about
     30s).
3. The watcher's output, including `print` and errors, is in
   `build\tablet\<slot>.log`. Its state is in `build\tablet\<slot>.status.json`.

Rules:
- Each checkout installs its own copy, keyed by a *slot* (default: the git
  branch), with package `com.encoresheets.encore_sheets.dev.<slot>`. Pass
  `-Slot name` to override it. The launcher names it "<branch> · Encore"
  (without a `claude/` prefix) and puts a band in the slot's colour on its
  icon. In the app, a badge in the bottom-left corner shows the slot, the
  commit it runs (`+changes`: with uncommitted edits) and when it was loaded.
  The watcher updates it after every reload. Settings › More › Advanced
  options › This build shows the same details.
- `.\tool\tablet.ps1 -List` shows every dev copy on the tablet: its checkout,
  branch, the commit it runs, its watcher, and which one is in front.
  `-Prune` lists copies whose branch or worktree is gone. Run
  `-Prune -Force` (which uninstalls them and deletes their data) only when
  the user asks.
- These scripts need the network, adb and files outside the repo (Gradle, FVM
  and Android SDK caches). Run them outside the command sandbox.
- Stop your watcher with `.\tool\tablet.ps1 -Stop` when your session's work is
  done.
- Don't uninstall other slots' apps, don't stop other slots' watchers, and don't
  touch packages that aren't `com.encoresheets.encore_sheets.dev.*`.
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
- Icons: Tabler only (`TablerIcons` from `flutter_tabler_icons`, drawn with
  the `AppIcon` widget). Don't use Material `Icons`, `CupertinoIcons` or Font
  Awesome in app code.
- Tests mirror `lib/` under `test/`.
- Keep files under ~300 lines. When a file would grow past that, split it
  first: move widgets into their own files, and logic into `lib/core/` or
  the feature's own subfolders.
