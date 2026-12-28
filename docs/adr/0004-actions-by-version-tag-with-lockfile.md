# GitHub Actions by full version tag, pinned to commits by a lockfile

The workflows reference third-party actions by full version tag, for example `actions/checkout@v7.0.1`. The [lockfile](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles) `.github/workflows/actions.lock` pins each action to a commit. The GitHub CLI extension `gh actions-lock` writes the lockfile.

A tag can move to another commit, but the locked commit stays the same, so a moved tag cannot change the code that runs. The lockfile also pins actions that run inside other actions: `subosito/flutter-action@v2.24.0` uses `actions/cache@v5`. The tags stay in the workflow files because Dependabot alerts cover only actions referenced by semantic version, not by commit SHA.

## Consequences

- Each change to a `uses:` line needs a run of `gh actions-lock` (see [CI](../../CONTRIBUTING.md#ci)).
- The required check "Actions lockfile" runs `gh actions-lock --verify`. The check also fails if a full version tag moved upstream, so it can turn red on an unrelated pull request.
- The GitHub policy "Require lockfile" stays off.

## Considered options

- **Commit SHAs in the workflow files**: they need no lockfile and no extension, but Dependabot alerts do not cover them, and actions inside other actions stay unpinned.
- **Version tags without a lockfile**: no extra step after a change, but a moved tag changes the code that runs.
