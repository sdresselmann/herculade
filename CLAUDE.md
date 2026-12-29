# Herculade

Flutter app for Android and the web, with Firebase as the backend. The rules of `CONTRIBUTING.md` also apply to you; this file adds only what is specific to Claude Code.

## Commands

- Format: `dart format <file>`
- Tests: `flutter test`
- Emulator tests: `tool/emulator_tests.sh` (see rule 4)
- Analyzer: the `flutter analyze` command in `tool/git_hooks/pre-commit`, which holds the folder list
- Starting the emulators: "Running the app locally" in `CONTRIBUTING.md`

## Agent rules

1. Run `flutter` and `dart` from WSL, not `flutter.bat`. The sandbox cannot run Windows binaries. The one exception is a check of the Windows side, such as `flutter test` with the Windows SDK: run it outside the sandbox.
2. Use WSL git, not `git.exe`, also for worktrees. The sandbox cannot run Windows binaries, and Windows git cannot open a worktree that WSL git created. The one exception is a test of the git hooks with Windows git: run it outside the sandbox, in a throwaway clone. Run a checkout, merge, or rebase that changes `.claude/settings.json` outside the sandbox: the file is write-protected there, and git can leave the old version in place.
3. Stage files by explicit path, never with `git add .` or `git add -A`. The sandbox shows placeholder files such as `.bashrc` in the repository.
4. Run `npm_config_cache=$TMPDIR/npmc tool/emulator_tests.sh rules` in the sandbox; the default npm cache is not writable there. Run the `web` and `android` parts only outside the sandbox: it blocks the Unix sockets that Chrome needs and the Windows binaries that the Android part uses.
5. Write each pull request body by filling `.github/pull_request_template.md`, not in the format of the global `mattpocock-skills:pr` skill. The skill brings its own sections, so the definition-of-done checklist would be missing.

## Sandbox configuration

`.claude/settings.json` holds the sandbox permissions. It cannot show three things:

- A folder in `allowWrite` must exist before the session starts, otherwise its entry has no effect. The WSL setup in `CONTRIBUTING.md` creates the folders.
- `TAR_OPTIONS` is set because `tar` as root tries to restore the archive owners. The sandbox forbids this, and downloads of Flutter artifacts would fail.
- After `flutter precache --force`, run `flutter --version` once outside the sandbox. The command deletes the stamp of the Flutter tool, and the sandbox blocks the rebuild, so every later `flutter` command would fail.

## Where to look

Read the matching source before you start:

- Setting up or upgrading the toolchain: "Toolchain setup" in `CONTRIBUTING.md`
- Writing or running tests: "Running the tests" and "Running the emulator tests" in `CONTRIBUTING.md`
- Creating a branch, commit, or pull request: "Git hooks", "Branches", "Commits", "Merging", and "Definition of done" in `CONTRIBUTING.md`
- Changing workflows or dependencies: "CI" and "Dependabot" in `CONTRIBUTING.md`
- Changing an app in a Firebase project: "Regenerating the Firebase options" in `CONTRIBUTING.md`
- Creating or labeling issues, or adding a document: "Labels" and "Docs" in `CONTRIBUTING.md`
- Naming a domain concept: `GLOSSARY.md`
- Making or questioning a technical decision: `docs/adr/`
- Deciding whether a feature belongs in the MVP: `docs/mvp-scope.md`
- Adding or changing a module: `docs/module-design.md`
