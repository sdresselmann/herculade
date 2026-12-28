# Integration test in Chrome and on Android for every pull request

CI runs the integration test in Chrome and on the Android emulator on every pull request. In #6, Android blocked HTTP to the Auth emulator. Only Android has this error, so a run in Chrome cannot show it.

Pull requests that change only Markdown files skip both runs, because Markdown cannot break the app.

Revisit this if the Android emulator proves flaky on the CI runner. The Android part then runs only after the merge.

## Considered options

- **Only Chrome on pull requests, Android after the merge**: a flaky Android emulator cannot block a pull request, but an Android-only error reaches `main` before CI finds it.
