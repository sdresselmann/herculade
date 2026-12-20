# Two Firebase projects: dev for pull request previews, prod for the live app

The app uses two Firebase projects: a development project ("dev") and a production project ("prod"). With one project, every pull request preview channel of #13 runs against the same Firestore database as the live app. A bug in a pull request can then change real training data.

Debug runs and all tests keep using the local Auth and Firestore emulators (#4, #5, #6). Only the pull request preview channels use the dev project. Each pull request preview deploys the pull request's web build, `firestore.rules`, and `firestore.indexes.json` to the dev project.

A merge to `main` deploys to the prod project, which serves the live URL. The Android release APK (#14) connects to the prod project.

The dev project holds only test accounts and test data, and nothing backs it up. The backup of #24 covers only the prod project. Both projects stay on the Spark plan.

The build picks the dev or the prod project at build time. #4 decides how the build picks it, for example with `--dart-define` or with build flavors.

## Consequences

- The repository holds a Firebase configuration for each project.
- CI needs a Workload Identity Federation setup and a deploy service account in each project.
- Every web build and every APK build picks its project at build time.
- A change to `firestore.rules` or `firestore.indexes.json` reaches the dev project with the pull request preview and reaches the prod project with the merge to `main`.
- Test data in the dev project has no backup.

## Considered options

- **One project, no pull request previews, checks only against the emulators**: no pull request gets a check in a real browser before the merge.
- **One project, with the backup of #24 as the safety net**: a bug in a pull request can still change real training data.
