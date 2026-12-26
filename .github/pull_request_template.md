<!-- Without an issue, delete the `Closes #` line. -->
Closes #

## Summary

<!-- The smallest view that shows the change: a diff sketch, file tree, call tree, or Mermaid diagram, with one or two sentences. -->

## Before review

- [ ] The title follows the commit format `type(scope): description (#<issue>)`, without ` (#<issue>)` if there is no issue, because it becomes the merge commit message.
- [ ] The pull request carries exactly one category label, `enhancement` or `bug`.
- [ ] If the branch is behind `main`, it is rebased onto `main` ("Update with rebase" or `git rebase main`), not updated by merging `main` in.

## Definition of done

- [ ] All acceptance criteria are checked, with evidence below.
- [ ] New logic has tests, and `flutter test` passes.
- [ ] `flutter analyze` reports nothing, and `dart format` changes nothing.
- [ ] New UI text lives in the ARB file (ADR 0007).
- [ ] Docs are updated where needed (glossary, ADR, `CONTRIBUTING.md`).
- [ ] If there is an issue, it closes only through the `Closes #<issue>` line above.

## Evidence

<!-- For each acceptance criterion: command output, test name, or screenshot. -->

## Merge Danger

<!-- Door: two-way if a revert of the merge commit undoes everything; one-way if not (deleted data, a migration, a published release). Blast radius: what breaks for whom if this is wrong. -->

**Door:** 

**Blast radius:** 
