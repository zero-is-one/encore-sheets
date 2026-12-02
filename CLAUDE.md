# Encore Sheets

Flutter app: digital sheet music reader and library manager. Tablet-first
(Android, iPad), plus macOS and Windows desktop.

Product decisions the user has already made are in `docs/decisions.md`:
build to them and don't re-ask. One-time machine setup is in `docs/setup.md`.

## Commands

The Flutter version is pinned in `.fvmrc`. Always go through FVM, never a
global `flutter`:

- `fvm flutter pub get`
- `fvm flutter analyze` — must be clean
- `fvm flutter test`
- `fvm flutter run -d windows`

## Checks

Keep checks fast. After each change, run the smallest check that covers it:

- `fvm flutter analyze --no-pub <changed files or folders>`
- `fvm flutter test --no-pub --reporter failures-only <matching test files>`
  (use `--reporter compact` if the pinned Flutter rejects `failures-only`).
  Don't pipe the output through `Select-Object -Last N`: it hides the
  failure details and holds back all output until the run ends.
- Skip tests for UI-only tweaks that have no tests.

Before a commit, run `fvm flutter analyze --no-pub` on the whole project and
the tests for the features you touched. **The full test suite (about 5
minutes) runs once per feature, when its branch is merged:** the session
board's Close button, or `.\tool\close-branch.ps1 <branch> -Mode Merge`,
runs it before merging. Work committed straight on `main` runs the full
suite before its commit instead, unless the commit touches no Dart code.

**One heavy job at a time.** Run a full test suite, a build, or anything else
that takes minutes through `.\tool\heavy.ps1`, for example
`.\tool\heavy.ps1 fvm flutter test --no-pub --reporter compact`. It waits for
a machine-wide lock, so two sessions never run one at the same time (the
machine has 8 GB of RAM). Merges take the same lock.

## Feature checklist

Every feature, in this order:

1. Work on your own branch (a worktree), unless the user says to work on
   `main`. Don't merge a branch into `main` yourself.
2. Follow the conventions below.
3. New strings go in `app_en.arb` only, with their `@key` description. Don't
   translate them: a batch pass does that later (see `lib/l10n/README.md`).
4. Write tests for new logic, mirroring `lib/` under `test/`.
5. Run the pre-commit checks above, then commit each coherent piece without
   asking. Leave unrelated working-tree changes out of the commit. Pushing
   and opening PRs need the user's OK.
6. Don't use the test tablet unless the user asks. When they do, follow
   `docs/tablet.md`.
7. When you're done, say so with the branch and commit. The user merges it
   from the session board, which runs the full test suite first.
8. If your brief asks for status messages or a task-list file, keep them
   current.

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
- Every user-visible string lives in `lib/l10n`.
- Keep files under ~300 lines. When a file would grow past that, split it
  first: move widgets into their own files, and logic into `lib/core/` or
  the feature's own subfolders.

## Orchestrating sessions

When you start other sessions, keep each brief short: the task, the files,
what done looks like, and "follow CLAUDE.md's Feature checklist". Also tell
each session to:

- Send a short status message back to the starting session (SendMessage to
  its `local_…` id) when it starts work, stops to wait for the user (with the
  question), resumes after the user answers it directly, is blocked or fails,
  and finishes (with branch, commit and a one-line result). The app only
  reports ends of turns, so without these the session board goes stale.
- Find its own id with `mcp__ccd_session_mgmt__get_session` (session_id
  `self`); don't promise to message it, since messages wait until its turn
  ends.
- On every `update_plan` call, overwrite
  `build/board/plan-<its local_ session id>.json` in its own checkout with
  `{"updatedAt", "items": [{"content", "status": completed|in_progress|pending}]}`.
  Set that path as the board card's `planFile`.

Update the board card from each status message as it arrives.
