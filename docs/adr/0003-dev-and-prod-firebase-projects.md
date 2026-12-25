# Two Firebase projects: dev for pull request previews, prod for the live app

The app uses two Firebase projects: a development project ("dev") and a production project ("prod"). With one project, every pull request preview channel of #13 runs against the same Firestore database as the live app. A bug in a pull request can then change real training data.

Local runs, integration tests, and security rules tests use the local Auth and Firestore emulators (#4, #6). Unit, module, and widget tests need no emulators (#5). Only the pull request preview channels use the dev project. Each pull request preview deploys the pull request's web build, `firestore.rules`, and `firestore.indexes.json` to the dev project.

A merge to `main` deploys to the prod project, which serves the live URL. The Android release APK (#14) connects to the prod project.

The dev project holds only test accounts and test data, and nothing backs it up. The backup of #24 covers only the prod project. Both projects stay on the Spark plan.

Every build and every local run picks its backend at build time with `--dart-define-from-file=config/<env>.json`, on Android and on the web. The build uses no flavors. `flutter build web` has no `--flavor` option, and Flutter does not support flavors on the web (flutter/flutter#152900, closed as not planned). The key `ENV` in the config file holds `local`, `dev`, or `prod`. A local run uses `config/local.json`.

- `local` connects to the Auth and Firestore emulators under the demo project ID `demo-herculade`.
- `dev` and `prod` connect to the matching Firebase project.

If `ENV` is empty or unknown, the app stops with an error that names the missing argument.

## Consequences

- The repository holds a Firebase configuration for each project.
- CI needs a Workload Identity Federation setup and a deploy service account in each project.
- Every build, local run included, passes `--dart-define-from-file=config/<env>.json` to choose its backend.
- A change to `firestore.rules` or `firestore.indexes.json` reaches the dev project with the pull request preview and reaches the prod project with the merge to `main`.
- Test data in the dev project has no backup.

## Considered options

- **One project, no pull request previews, checks only against the emulators**: no pull request gets a check in a real browser before the merge.
- **One project, with the backup of #24 as the safety net**: a bug in a pull request can still change real training data.
