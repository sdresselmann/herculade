# Herculade rewrite: MVP scope

Agreed on 2026-11-30 in a grilling session (step 3 of the plan in [Old repo analysis](https://github.com/sdresselmann/herculade/wiki/Old-repo-analysis), section 7).

## Decision

- **Rewrite, not rescue.** The old code is reference only; nothing is ported.
- The rewrite lives in a **new repository**; the old repository gets archived.
- Purpose: personal use. It replaces a paper notebook (date on top, one line per set), which is hard to plan with, search by date or analyse. A spreadsheet is not an alternative: a day table inside a calendar takes too much setup.

## Done when

1. You can **register, log in and log out** (email/password).
2. A **simple month calendar** shows which days have a training; tapping a day opens that day's table.
3. You can fill in the **day table**: exercises, each with **one row per set** (warmup sets included and marked as warmup), and each set showing **planned** and **done** reps and weight. Each exercise has an optional free-text **comment**.
4. All data is **stored** and visible again on **Android and in the browser on a PC**.

Anything that is not needed for these four points is out of scope.

## Rules

- **Exercise catalog:** it builds itself from use. Tapping a row lets you pick a new exercise or a recently used one. An exercise stays in the catalog as long as at least one exercise entry uses it. Renaming an exercise renames it on every training day, and its history stays together. Exercise names are unique, ignoring case. Renaming an exercise to a name that already exists asks first, then merges the two into one exercise.
- **Planned values** are prefilled from the most recent training day *before* the day being edited that has the **same exercise** (matched by the exercise's identity, not its name text), never from a later day. If both days have the exercise more than once, the entries are matched by their order within the day. The new entry copies **all** sets of the matched earlier entry, in order, warmups included; extra sets are added by hand and start empty. Each set is prefilled as follows:
  - working set: judged **per set**. The set is **met** when done reps ≥ planned reps **and** done weight ≥ planned weight. Only a met set increases: last **done** weight + 2.5 kg, with last time's **planned** reps (planned 5 × 100, done 7 × 100 → planned 5 × 102.5). Progression never changes reps; rep changes are always manual. A set that missed either value repeats its last **planned** reps and weight unchanged (planned 5 × 100, done 4 × 90 → planned 5 × 100 again). A set with done values but **no planned values** (first time, or added unplanned) repeats its done values unchanged, with no increase (done 5 × 60 → planned 5 × 60);
  - warmup set: the last done values, unchanged.
- **Done values** are what was actually lifted. Planned values are never overwritten; both are kept.
- You usually plan only the next training day.
- A day counts as a **training day** as soon as it has an exercise entry, even if no done values are filled in. The calendar marks it the same way, and you can delete a whole training day by hand.
- Progression always uses the most recent earlier day with the same exercise, even if that day was skipped. Sets without done values give empty planned values.

## Assumptions (confirmed)

- Weights are in kg only; bodyweight exercises use 0 kg.
- All data is per user, keyed by Firebase `uid`.
- The same exercise can appear more than once on one day.

## Tech

- Flutter, targeting **Android** and **web** (browser on the PC). No Windows desktop app.
- **Firebase Auth + Firestore** in a **new Firebase project**; no data migration from the old project.
- The MVP may be **online-only**.
- This replaces the drift recommendation in `docs/research/2026-11-tech-stack.md`. The reasons: syncing two devices is now part of the MVP, offline can wait, and FlutterFire supports Android and web fully (Windows only for development). Record this as an ADR in step 4.

## Open design problem

- How the day table shows planned and done values side by side on a phone screen. Solve it in the prototype step (step 6).

## After the MVP (in order)

1. Offline use on Android (Firestore persistence).
2. Statistics (e.g. weight over time per exercise, volume, frequency).
3. A smarter increase rule: a bigger step when done beat planned by a wide margin.
4. Progression skips earlier days whose sets have no done values (skipped days).
5. Later, unordered: week view, day labels ("Leg day"), rest-day markers, copying whole days or templates, a Windows desktop app.
