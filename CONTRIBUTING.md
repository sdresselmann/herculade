# Contributing

## Toolchain setup

Herculade is a Flutter app for Android and the web. The developer machine runs Windows with WSL2 and has two Flutter SDKs, both git checkouts of tag `3.50.4` (Dart 3.14):

- **Windows SDK** in `C:\dev\flutter`: the main toolchain for IntelliJ, the Android emulator, and Chrome.
- **WSL SDK** in `$HOME/flutter`: the toolchain for the coding agent (Claude Code), which runs in a WSL sandbox that cannot run Windows binaries. This SDK also runs the web part of the [emulator tests](#running-the-emulator-tests). The coding agent uses it for tests, `flutter analyze`, and `dart format`.

Both SDKs sit on the tag of the Flutter version that `pubspec.yaml` pins (see [Upgrading Flutter](#upgrading-flutter)). Both SDKs rewrite `.dart_tool/package_config.json`, so run `flutter pub get` after you switch from one side to the other. [`CLAUDE.md`](CLAUDE.md) holds the rules for the coding agent and explains its sandbox configuration. [`.claude/settings.json`](.claude/settings.json) holds the sandbox permissions, `TAR_OPTIONS`, and the hook that formats edited Dart files.

Run the Windows steps in PowerShell and the WSL steps in bash, in this order.

### Windows

1. Check that Oracle JDK 25 (in `C:\Program Files\Java\jdk-25`), Chrome, and git are installed.

   The JDK installer suggests a folder with the full version, for example `jdk-25.0.5.1`. On the "Destination Folder" page, change the folder to `jdk-25`. Otherwise, the path changes with an update.

2. Install the Flutter SDK and add `C:\dev\flutter\bin` to the user PATH. Open a new terminal afterwards.

   ```powershell
   git clone https://github.com/flutter/flutter.git C:\dev\flutter
   git -C C:\dev\flutter checkout 3.50.4
   [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ';C:\dev\flutter\bin', 'User')
   ```

3. Point Flutter at JDK 25. Without Android Studio, Flutter finds no JDK by itself.

   ```powershell
   flutter config --jdk-dir "C:\Program Files\Java\jdk-25"
   ```

4. Check the Android SDK in `%LOCALAPPDATA%\Android\Sdk`. It needs platform-tools, emulator, build-tools 34 and 35, and platforms 34 and 35. Step 6 installs any that are missing.

5. Install the Android command-line tools. Without them, `flutter doctor` reports an error.

   1. Download "Command line tools only" for Windows from https://developer.android.com/studio. The download sits below the Android Studio `.exe`.
   2. Compare the SHA-1 of the zip with the checksum on that page.
   3. Extract the zip. It contains a top-level `cmdline-tools\` folder; move that folder to `%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest`.
   4. Check that `cmdline-tools\latest\bin\` contains `android.exe`, `sdkmanager.bat`, and `avdmanager.bat`.

   ```powershell
   Get-FileHash -Algorithm SHA1 <path-to-zip>
   ```

6. Install the SDK packages for API 36: the platform, the NDK, and an emulator system image. NDK 28.2.13676358 is the default NDK of Flutter 3.50.4. The new Android CLI writes package names with `/`.

   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install platforms/android-36 ndk/28.2.13676358 system-images/android-36/google_apis/x86_64
   ```

   On a machine without the packages of step 4, install them as well and accept the licenses:

   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android.exe" sdk install platform-tools emulator build-tools/34.0.0 build-tools/35.0.0 platforms/android-34 platforms/android-35
   flutter doctor --android-licenses
   ```

   > **Warning:** Do not use `sdkmanager`. In cmdline-tools 24.0.0, `sdkmanager` is a deprecated wrapper around `android.exe`. The wrapper splits its arguments at `;`, installs nothing, and still exits with code 0.

7. Create the emulator `api36`. `avdmanager` still takes the old package names with `;`. `JAVA_HOME` must point to JDK 25 if `java` is not on the PATH, `--%` stops PowerShell from changing the arguments, and `'no'` answers the prompt for a custom hardware profile.

   ```powershell
   $env:JAVA_HOME = 'C:\Program Files\Java\jdk-25'
   'no' | & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat" --% create avd -n api36 -k "system-images;android-36;google_apis;x86_64" -d pixel_7
   ```

8. Verify the setup. `flutter doctor` shows no errors for the Android toolchain and Chrome. The warning `[!] Flutter … channel [user-branch]` is expected, because the SDK sits on a tag and not on a channel. After the emulator starts, `flutter devices` lists `emulator-5554 • Android 16 (API 36)`.

   ```powershell
   flutter doctor
   flutter emulators --launch api36
   flutter devices
   ```

### Optional: FVM on Windows

If you work on several Flutter projects, FVM (Flutter Version Management) can manage their SDKs side by side. `.fvmrc` names the same Flutter version as `pubspec.yaml`. The setup above stays in place, because FVM only adds another Windows SDK, for IntelliJ.

1. Turn on Developer Mode in the Windows settings. Without it, Windows allows the link that `fvm use` creates only with administrator rights.
2. Install FVM and add its folder to the user PATH. Open a new terminal afterwards. For the terminal in IntelliJ, restart IntelliJ, because a new tab keeps the old PATH.

   ```powershell
   dart pub global activate fvm
   [Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ";$env:LOCALAPPDATA\Pub\Cache\bin", 'User')
   ```

3. Run `fvm use` in the repository root. It installs the SDK and links it as `.fvm/flutter_sdk`.
4. Set the Flutter SDK path in IntelliJ to `.fvm/flutter_sdk` in the repository.

Commands that call plain `flutter` or `dart`, such as the `pre-commit` [hook](#git-hooks) and the `android` part of the [emulator tests](#running-the-emulator-tests), keep using the SDK on the PATH.

### WSL (Ubuntu 22.04)

9. Install JDK 25, `jq`, `bubblewrap`, `socat`, and the packages for the [emulator tests](#running-the-emulator-tests) if they are missing. Firebase CLI 16 refuses Java older than 25. The Claude Code hook that formats edited Dart files reads its input with `jq`. The sandbox of Claude Code needs `bubblewrap` and `socat`; without them, Claude Code runs commands without the sandbox by default. `tool/emulator_tests.sh` needs `unzip` for its downloads and the libraries for headless Chrome.

   ```bash
   sudo apt install openjdk-25-jdk-headless
   sudo apt install jq bubblewrap socat unzip libasound2 libatk-bridge2.0-0 libgbm1 libnss3 libxcomposite1 libxdamage1 libxfixes3 libxkbcommon0 libxrandr2
   ```

10. Install the Flutter SDK and put it first on the PATH, so that `flutter` resolves to the Linux SDK and not to the Windows `flutter.bat`. `flutter --version` shows Flutter 3.50.4 and Dart 3.14.4.

    ```bash
    git clone https://github.com/flutter/flutter.git ~/flutter && git -C ~/flutter checkout 3.50.4
    echo 'export PATH="$HOME/flutter/bin:$PATH"' >> ~/.bashrc
    source ~/.bashrc
    flutter --version
    ```

11. Install Node 24 with nvm.

    ```bash
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
    source ~/.bashrc
    nvm install 24
    ```

12. Install the Firebase CLI and the FlutterFire CLI. Both commands print a version; at the time of writing, `firebase` prints 16.0.1 and `flutterfire` prints 1.5.0. npm skips the install scripts of `protobufjs` and `re2`. The Firebase emulators do not need these scripts.

    ```bash
    npm install -g firebase-tools@16
    dart pub global activate flutterfire_cli
    echo 'export PATH="$PATH":"$HOME/.pub-cache/bin"' >> ~/.bashrc
    source ~/.bashrc
    firebase --version
    flutterfire --version
    ```

13. Turn on the [git hooks](#git-hooks) in your clone of this repository.

14. Create the folders that the coding agent may write to. The agent cannot create them from inside the sandbox, and a permission for a missing folder has no effect. Run the command from the repository root, because it reads the list from `.claude/settings.json`.

    ```bash
    jq -r '.sandbox.filesystem.allowWrite[]' .claude/settings.json | sed "s|^~|$HOME|" | xargs mkdir -p
    ```

    Then turn on the sandbox with `/sandbox` in Claude Code. The committed `.claude/settings.json` does not turn it on, because that is a personal setting.

### Upgrading Flutter

The Renovate GitHub app by Mend opens a pull request for each stable Flutter version, patches included, three days after its release, configured in `renovate.json`. The pull request changes the Flutter version in `pubspec.yaml`, `pubspec.lock`, and `.fvmrc`. As long as nobody else pushes to its branch, Renovate moves the open pull request up to newer versions, so it can wait until you want the upgrade.

Renovate does not touch `environment: sdk`, because Dart ships with Flutter. Raise this lower bound by hand when you want new language features.

1. When you want the upgrade, look at the checks of the Renovate pull request. If a check fails only because the new version needs a change in the repository, continue; the commit in step 2 makes that change. Then the developer moves both SDKs to the new tag. On Windows, first close every program that runs Dart from this SDK, such as IntelliJ; otherwise the Dart update fails because its files are in use. Run these commands in the folder of each SDK:

   ```bash
   git fetch --tags
   git checkout <tag>
   flutter --version
   ```

   This comes before the commit in step 2, because `pubspec.yaml` pins the exact version. With the old SDK, the `pre-commit` [hook](#git-hooks) fails for every commit that changes more than Markdown files.

   If the default NDK changed, install the new one on Windows (step 6 of the [Windows setup](#windows)).

   If you use [FVM](#optional-fvm-on-windows), also run `fvm use` on the Renovate branch. If IntelliJ then shows an SDK path under `fvm\versions\`, select `.fvm/flutter_sdk` again. `fvm use` does not replace moving both SDKs, because the hook uses the SDK on the PATH.

2. The coding agent rebases the branch onto `main` if needed and adds one commit. The commit contains:

   - In `CONTRIBUTING.md`, the versions of Flutter, the bundled Dart, and the default NDK, where they changed.
   - If the Flutter templates changed, the new versions from the table below. A Flutter upgrade does not change files in `android/`.
   - Whatever the failing checks need, for example the regenerated `lib/l10n/app_localizations*.dart` files (run `flutter pub get`).

3. The developer pushes the branch and merges the pull request once all required checks pass.

The template versions are in `packages/flutter_tools/lib/src/android/gradle_utils.dart` of the Flutter SDK:

| Tool | File in this repository | Constant in `gradle_utils.dart` |
| --- | --- | --- |
| Gradle | `android/gradle/wrapper/gradle-wrapper.properties` | `templateDefaultGradleVersion` |
| Android Gradle Plugin | `android/settings.gradle.kts` | `templateAndroidGradlePluginVersion` |
| Kotlin | `android/settings.gradle.kts` | `templateKotlinGradlePluginVersion` |

The default NDK is `ndkVersion` in the same file.

## Running the app locally

A local run connects the app to the Firebase Auth and Firestore emulators. The emulators run under the demo project `demo-herculade` (alias `default` in `.firebaserc`) and keep test accounts and test data in `.emulator-data/`, which git ignores.

1. Start the Firebase emulators in WSL from the repository root.

   ```bash
   firebase emulators:start --project demo-herculade --import=.emulator-data --export-on-exit
   ```

2. To run the app on Android, start the Android emulator `api36` (step 7) from a Windows terminal. For Chrome, skip this step.

   ```powershell
   flutter emulators --launch api36
   ```

3. Start the app. In IntelliJ, pick the device in the toolbar, Chrome or the Android emulator, and run the shared run configuration `App (local)` from `.run/`. Outside IntelliJ, pass `--dart-define-from-file=config/local.json` to `flutter run`.

4. Stop the Firebase emulators: press Ctrl+C once and wait for `Export complete`. The emulators export the data to `.emulator-data/`. A second Ctrl+C aborts the export: the data of this session is lost, and port 8080 can stay in use.

## Running the tests

The tests in `test/` need no Firebase connection and no emulators. The integration test in `integration_test/` and the security rules tests in `rules_test/` need the Firebase emulators and run with a separate script (see [Running the emulator tests](#running-the-emulator-tests)).

Widget tests override `firestoreProvider` (`lib/backend.dart`) in a `ProviderScope` and replace Firestore with the in-memory `fake_cloud_firestore`. `test/backend_test.dart` shows how.

Run all tests in `test/`, or pass a path to run one part:

```bash
flutter test
flutter test test/backend_test.dart
```

`test/` mirrors `lib/`: the tests of `lib/backend.dart` are in `test/backend_test.dart`. The exception is `test/flutter_version_test.dart`, which checks that `.fvmrc` and `pubspec.yaml` name the same Flutter version. Within `test/`, test levels have no folders or tags of their own, because the level follows from the module. In the planned module design, `domain` gets unit tests, `training_log` gets module tests, and the screens get widget tests (see [Test plan by seam](docs/module-design.md#test-plan-by-seam)).

`flutter test --coverage` writes the coverage to `coverage/lcov.info`, which git ignores. There is no minimum coverage.

## Running the emulator tests

Stop the local Firebase emulators first; the script aborts if one of their ports is in use. Then run all three parts in WSL, or pass the name of one part. The script stops at the first part that fails.

```bash
tool/emulator_tests.sh
tool/emulator_tests.sh rules
```

- **`rules`** tests `firestore.rules` against the Firestore emulator.
- **`web`** runs the integration test in headless Chrome.
- **`android`** runs the integration test on the Android emulator `api36`. In WSL, it uses the Windows Flutter and Android SDKs. On a Linux machine such as the CI runner, it uses the Linux Flutter SDK and the Android SDK in `ANDROID_HOME`. If `api36` is not running, the script starts it without a window and stops it afterwards. If `api36` is already running, it stays running, but the test replaces the installed Herculade app and removes it afterwards.

Each part starts its own Firebase emulators with empty data and leaves `.emulator-data/` untouched.

Beyond the [toolchain setup](#toolchain-setup), there is nothing to install by hand. The script runs `npm ci` in `rules_test/` when the lock file changes. After a change to `rules_test/package.json`, update the lock file with `npm --prefix rules_test install`. For the web part, the script downloads a pinned chrome-headless-shell and the matching ChromeDriver (about 150 MB) into `.chrome-for-testing/`, which git ignores.

To update Chrome, set `chrome_version` in the script to a version from https://googlechromelabs.github.io/chrome-for-testing/.

After a run of the `rules` part, `flutter analyze` is slow on the Windows drive, because it also watches `rules_test/node_modules/`. Run the `flutter analyze` command from `tool/git_hooks/pre-commit` instead, which passes only the Dart folders.

If the web or Android part fails, check `build/chromedriver.log` or `build/android-emulator.log`.

## Git hooks

The git hooks in `tool/git_hooks/` run checks before each commit. Turn them on once per clone. The setting applies to Windows git, WSL git, and linked worktrees. Use a linked worktree only with the git that created it, because Windows git and WSL git cannot read each other's worktree paths.

```bash
git config core.hooksPath tool/git_hooks
```

When Claude Code creates a worktree, it replaces this value with an absolute WSL path. Windows git finds no hooks there and skips them without a message. Run the command again before you commit with Windows git.

- **`pre-commit`** checks the staged Dart files with `dart format` and runs `flutter analyze` on all Dart folders, including files that are not staged. If only Markdown files are staged, the hook skips both checks.
- **`commit-msg`** checks the commit subject (see [Commits](#commits)).

No hook runs the tests, so you can push unfinished work. [CI](#ci) runs them on every pull request that changes more than Markdown files; to run them locally, see [Running the tests](#running-the-tests).

To push a branch with Windows git from a linked worktree that WSL git created, commit in the worktree, then run `git push -u origin <branch>` in the main checkout. The branch does not have to be checked out there.

The option `--no-verify` of `git commit` skips the hooks.

`pre-commit` checks the working tree, not a copy of the commit. This has two effects:

- An error that you fixed in the working tree but did not stage passes the hook. [CI](#ci) catches it on the pull request, because CI checks the committed files.
- In a partial commit, an unfinished file can block the commit. Set the file aside with one of these commands, and bring it back with `git stash pop` after the commit:

  ```bash
  git stash push --keep-index -- <file>  # tracked file
  git stash push -u -- <file>            # untracked file
  ```

## CI

GitHub Actions checks every pull request. `main` accepts a pull request only if all required checks pass and the branch is up to date with `main`.

| Workflow | Job | What it checks |
| --- | --- | --- |
| Analyze | `Detect changes for Analyze` | Whether the pull request changes only Markdown files |
| Analyze | `Format and analyzer` | `dart format`, `flutter analyze`, and that `pubspec.lock` and the generated localizations are up to date |
| Test | `Detect changes for Test` | Whether the pull request changes only Markdown files |
| Test | `Unit and widget tests` | `flutter test`, with the coverage as an artifact |
| Test | `Security rules and web integration tests` | The `rules` and `web` parts of the [emulator tests](#running-the-emulator-tests) |
| Test | `Android integration test` | The `android` part of the emulator tests ([ADR 0005](docs/adr/0005-integration-test-in-chrome-and-on-android.md)) |
| Test | `Release builds` | The web and APK release builds with `config/prod.json` |
| Pull request checks | `Commit messages and title` | Each commit subject and the pull request title (see [Commits](#commits)) |
| Pull request checks | `No merge commits` | That the branch contains no merge commits |
| Pull request checks | `Dependency review` | Known vulnerabilities in new or changed pub packages, npm packages, and GitHub Actions, but not in Gradle dependencies |
| Pull request checks | `Actions lockfile` | That `.github/workflows/actions.lock` matches the workflows ([ADR 0004](docs/adr/0004-actions-by-version-tag-with-lockfile.md)) |

Analyze and Test also run on each push to `main`, always with all jobs. Pull request checks also run when you edit the pull request, for example its title.

If a pull request into `main` changes only Markdown files, Analyze and Test run only their detect job and skip the others. The skip is an `if` on each job and not a `paths` filter on the workflow. A required check of a skipped workflow stays "Pending" and blocks the merge, but a skipped job counts as "Success".

The ruleset of `main` matches the required checks by job name. If you rename a job in the table or add one, change the ruleset too. The detect jobs must stay required: if one fails, GitHub skips the jobs that need it and counts them as "Success".

The Scorecard workflow rates how well the repository follows supply-chain practices. It runs every Monday and when you start it by hand in the Actions tab (`workflow_dispatch`). It does not run on pull requests, so it is not a required check.

Scorecard publishes its results to the Scorecard API and to code scanning in the Security tab. `.github/scorecard.yml` holds the annotations, which hide the alerts of a check, with their reasons.

CodeQL is a repository setting (default setup), not a workflow file. It scans only the GitHub Actions workflows and does not support Dart. It adds a check to pull requests that is not required. CodeQL is on because the workflows get deploy rights with #13 and the signing key with #14, so an insecure workflow could expose both. The [SAST check](https://github.com/ossf/scorecard/blob/main/docs/checks.md#sast) of Scorecard looks for a static analysis tool such as CodeQL.

CI reads the Flutter version from `pubspec.yaml`. The versions of Java, Node, and the Firebase CLI are in `.github/workflows/test.yml`; keep them in line with the [toolchain setup](#toolchain-setup).

Install the `gh actions-lock` extension once:

```bash
gh extension install github/gh-actions-lock
```

After each change to a `uses:` line, update the lockfile and commit it with the change:

```bash
gh actions-lock
```

## Regenerating the Firebase options

The FlutterFire CLI generates `lib/firebase_options_dev.dart` and `lib/firebase_options_prod.dart`. Regenerate them when an app in a Firebase project changes. Start with a clean working tree, because step 2 discards uncommitted changes in `android/` and `firebase.json`.

1. Log in with `firebase login`, then generate both files in WSL from the repository root.

   ```bash
   flutterfire configure -p herculade-dev --platforms=android,web -a io.github.sdresselmann.herculade -o lib/firebase_options_dev.dart --android-out=android/app/dev-tmp/google-services.json -y
   flutterfire configure -p herculade-prod --platforms=android,web -a io.github.sdresselmann.herculade -o lib/firebase_options_prod.dart --android-out=android/app/prod-tmp/google-services.json -y
   ```

2. Undo the other changes of the FlutterFire CLI. The app reads its options from the Dart files, so it needs neither `google-services.json` nor the Google services Gradle plugin.

   ```bash
   git restore android firebase.json
   rm -r android/app/dev-tmp android/app/prod-tmp
   ```

3. Add `// gitleaks:allow` to the end of each `apiKey` line in both files. These keys identify the Firebase project and are not secrets.

## Branches

A branch is named `<type>/<issue>-<short_description>`, for example `feat/12-day-table`. The type is a commit type (see [Commits](#commits)).

Small changes of type `fix` (including hotfixes), `refactor`, or `docs` do not always need an issue. Dependency updates from Dependabot and Renovate have no issue; their commit subjects start with `chore(deps)` or `chore(deps-dev)`. Every other change needs an issue.

If an issue exists, its number is required.

Without an issue, the branch name, the commit subjects, and the pull request title carry no issue number, and the pull request has no `Closes #<issue>` line. For example, the branch is `refactor/backend-config-names` and the commit subject is `refactor(firebase): name the backend config selection for what it does`.

A branch starts from `main` and holds one topic. A branch stacks on another branch only if it has a real dependency on that branch.

## Commits

Every commit on a branch and every pull request title has the format `type(scope): description (#<issue>)`, for example `feat(day-table): add a set row (#12)`. Without an issue, the format is `type(scope): description` (see [Branches](#branches)).

Why: every branch commit lands on `main`, and the pull request title becomes the merge commit message.

- **type**: a [Conventional Commits](https://www.conventionalcommits.org) type from the list in `tool/git_hooks/commit-msg`.
- **scope**: the area of the app or repo that the commit changes. The scope is mandatory; a change across the whole repository uses the scope `repo`. There are no topic labels, because the scope names the area.
- **description**: what the commit does, in the imperative.

The `commit-msg` [hook](#git-hooks) rejects every other subject, including `feat(app)!: …`, `fixup! …`, and the default merge subject of git. `git revert` skips this hook, so replace the default subject of a revert with one in the commit format yourself. [CI](#ci) runs the same check on every commit subject of the branch and on the pull request title.

## Merging

Pull requests are merged with a merge commit only.

If a branch is behind `main`, rebase it onto `main`; never merge `main` into the branch. Dependabot pull requests are an exception, see [Dependabot](#dependabot). On GitHub, use "Update with rebase". Locally, run:

```bash
git rebase main
git push --force-with-lease
```

Enable rerere once per clone. Rerere reuses a recorded conflict resolution when a rebase replays the same conflict.

```bash
git config rerere.enabled true
```

Tip: use `--first-parent` with `git log`, `git bisect`, and `git blame`. With it, git follows only the merge commits on `main`, one per pull request.

## Dependabot

Dependabot opens weekly update pull requests for pub, npm (`rules_test/`), and GitHub Actions, configured in `.github/dependabot.yml`. They run the same required checks as every other pull request.

- If a Dependabot pull request is behind `main`, comment `@dependabot rebase` instead of using "Update branch". Dependabot stops rebasing once someone else pushes to its branch, and "Update branch" with a merge adds a merge commit, which [CI](#ci) rejects.
- If the check `Actions lockfile` fails on a Dependabot pull request, run `gh actions-lock` (see [CI](#ci)) on its branch, commit, and push. From then on, rebase the branch yourself.

Gradle, the Android Gradle Plugin, and Kotlin change only with a [Flutter upgrade](#upgrading-flutter), because Flutter supports them only up to a fixed version. Dependabot therefore does not update them.

## Definition of done

An issue is done when:

1. All acceptance criteria are checked, with evidence in the pull request.
2. New logic has tests, and `flutter test` passes.
3. `flutter analyze` reports nothing, and `dart format` changes nothing.
4. New UI text lives in the ARB file ([ADR 0007](docs/adr/0007-german-ui-with-gen-l10n.md)). After a change to `lib/l10n/app_de.arb`, run `flutter pub get` and commit the regenerated `app_localizations*.dart` files with it; `flutter test` does not regenerate them.
5. Docs are updated where needed (glossary, ADR, `CONTRIBUTING.md`).
6. The issue closes only through `Closes #<issue>` in the pull request, so only once the code is on `main`.

[CI](#ci) enforces the commands of points 2 and 3 on every pull request that changes more than Markdown files. The `pre-commit` [hook](#git-hooks) runs the commands of point 3 earlier, but you can skip it, and git does not run it on a rebase, cherry-pick, or revert. If the hook did not run, run its commands yourself to find errors before CI does.

## Labels

- **State**: `needs-refinement` marks an issue that must be refined before work starts. The refinement replaces `needs-refinement` with `ready-for-agent`, `ready-for-human`, or both; until then, the issue carries neither. `ready-for-agent` and `ready-for-human` say who takes part. `wontfix` marks an issue that will not be done.
- **Category**: each issue and pull request carries exactly one category label, `enhancement` or `bug`. The category labels feed the release notes (#14).
- **Dependabot and Renovate**: their pull requests are exempt from the category rule. Dependabot pull requests carry the labels Dependabot creates.

There are no topic labels, because the commit scope names the area.

Blockers are native GitHub issue dependencies ("Blocked by" in the issue sidebar), not a section in the issue body. Milestones group issues into a rough schedule.

## Docs

If an agent needs a document, the document goes into `docs/` in the repository. Otherwise, it goes into the [wiki](https://github.com/sdresselmann/herculade/wiki).
