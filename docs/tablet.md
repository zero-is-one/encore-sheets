# Seeing changes on the test tablet

One Android tablet is attached over USB and shared by every session.

**Only use the tablet when the user asks** ("show it on the tablet", "push it
to the tablet"). By default don't start a watcher, build, install or push:
check work with `fvm flutter analyze` and the tests. Every tablet build costs
minutes and memory, and several sessions building at once crashed the
machine. When the user asks, push the change and leave checking it to them;
don't read screenshots unless they ask for that too. A task that measures
device behaviour the user asked about (touch, audio latency) may use the
tablet for that measuring. Stop the watcher when they're done looking.

A tablet build doesn't take the heavy-job lock by itself, so start one as
`.\tool\heavy.ps1 .\tool\tablet.ps1`.

## Workflow

1. Start the watcher as a background command (it runs until stopped):
   `.\tool\tablet.ps1 -Watch`
   It keeps `flutter run` alive for this checkout. Every save under `lib/` or
   `assets/` hot-reloads on the tablet in about 1 second. If a reload is
   rejected, it falls back to a hot restart. Changes to `pubspec.yaml` or
   `android/app` trigger a rebuild automatically. Starting takes about 30s
   when nothing native changed since this slot's copy was installed (it
   attaches to that copy instead of building), about 40s for a rebuild, and
   2-3min for a checkout's first build.
2. **After each change**, run `.\tool\tablet.ps1`. It asks the watcher to
   reload, brings this checkout's app to the front, and saves a screenshot to
   `build\tablet\<slot>.png` in about 3 seconds. Read the screenshot only if
   the user asked for that.
   - `-Full`: hot restart (about 4s), which resets app state. Use it when
     `initState`, `main()` or global state changed.
   - `-Screenshot`: screenshot only.
   - With no watcher running, it does a full build and install instead (about
     30s).
3. The watcher's output, including `print` and errors, is in
   `build\tablet\<slot>.log`. Its state is in `build\tablet\<slot>.status.json`.

## Rules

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
- Don't uninstall other slots' apps, don't stop other slots' watchers, and
  don't touch packages that aren't `com.encoresheets.encore_sheets.dev.*`.
- Release builds keep the real app ID `com.encoresheets.encore_sheets`.
