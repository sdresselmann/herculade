# Herculade rewrite: modules and seams

Step 5 of the plan in [Old repo analysis](https://github.com/sdresselmann/herculade/wiki/Old-repo-analysis) (section 7), 2026-11-30. Inputs: `docs/mvp-scope.md`, `GLOSSARY.md`, ADRs 0001 (Firebase) and 0002 (Riverpod, go_router). Terms in this file follow the codebase-design vocabulary: **module**, **interface**, **seam**, **adapter**, **depth**.

## Summary

Five modules. The design puts the app's complexity in two places:

- **`training_log`**: all storage behaviour behind a 7-method interface. That covers the Firestore layout, the catalog invariants, rename and merge, finding the previous day, and prefilling.
- **`domain`**: pure values and rules, with progression as a single function.

Everything else is thin. The UI never touches Firestore, and the domain never touches I/O.

```
app ──► account (Firebase Auth, thin)
 │
 ├─► calendar UI ─┐
 └─► day UI ──────┴─► training_log ──► Firestore      (seam: FirebaseFirestore instance via provider)
                           │
                           └─► domain (values, edits, progression; pure)
```

## Modules

### 1. `domain`: values, edits, progression (in-process)

| Type | Holds |
|---|---|
| `Date` | Calendar date without time or time zone; serialises as `yyyy-MM-dd`. Avoids the `DateTime` midnight and UTC bugs. |
| `Exercise` | `ExerciseId id`, `String name` |
| `SetValues` | `int? reps`, `double? weight` (kg). Null means empty. |
| `ExerciseSet` | `bool warmup`, `SetValues planned`, `SetValues done`. Named `ExerciseSet` because Dart already has `Set`; glossary term "Set". |
| `ExerciseEntry` | `ExerciseId exercise`, `List<ExerciseSet> sets`, `String comment` |
| `TrainingDay` | `Date date`, `List<ExerciseEntry> entries`; a training day exactly when `entries` is non-empty |

Edits are methods that return a new value, for example `day.updateSet(entry, set, done: …)`, `day.addSet(entry)` and `day.removeEntry(i)`. The UI composes them and hands the result to `TrainingLog.save`. All edit logic is testable without Firebase.

**Progression** is one pure function:

```dart
List<ExerciseSet> plannedSets(ExerciseEntry? previous);
```

`previous` is the entry with the same order index on the most recent earlier day that has this exercise; it is `null` when there is none. Callers never see the +2.5 kg rule, the warmup rule or the empty-values rule; they live only here. This is the module the "smarter increase rule" (post-MVP 3) will change, so locality matters most here.

### 2. `training_log`: storage (the deep module)

```dart
class TrainingLog {
  TrainingLog(FirebaseFirestore db, String uid);

  Stream<Set<Date>> trainingDates(Date from, Date to);   // calendar marks
  Stream<TrainingDay> day(Date date);                    // empty day if none
  Future<void> addExercise(Date date, String name);      // resolve or create the exercise, prefill, append
  Future<void> save(TrainingDay day);                    // whole-day write; no entries => day deleted
  Future<void> deleteDay(Date date);
  Stream<List<Exercise>> catalog();                      // most recently used first
  Future<RenameResult> rename(ExerciseId id, String newName, {bool merge = false});
}
```

The `RenameResult` is `renamed`, or `conflict(Exercise existing)`. On a conflict the UI asks, then calls again with `merge: true`. The confirmation stays in the UI, and the merge happens in one place.

**What the interface hides** (the reason this module exists, per the deletion test):

- **Layout:** `users/{uid}/exercises/{id}` holds `{name, nameLower, lastUsed}`. `users/{uid}/days/{yyyy-MM-dd}` holds `{date, exerciseIds[], entries[{exerciseId, comment, sets[…]}]}`. Days store only exercise IDs, so a rename is one write and history stays together.
- **Previous day lookup:** `days where exerciseIds array-contains X and date < D orderBy date desc limit 1`. This needs a composite index, so `firestore.indexes.json` lives in the repo.
- **Catalog invariants:** names are unique ignoring case (via `nameLower`). On `save` and `deleteDay`, exercises that lost their last entry are deleted. `lastUsed` drives the "recent" order.
- **Merge:** rewrites `exerciseId` in every day that uses the old exercise, then deletes it. **Open:** whether these writes go in one batch or one transaction is not decided yet.
- **`exerciseIds[]`** is derived from `entries` on every write; callers never maintain it.

**Concurrency:** whole-day writes mean last write wins per day (ADR 0001). That is acceptable for one user on two devices. Firestore's latency compensation updates the `day()` stream right away, even without offline persistence, so the UI needs no local copy or debounce. It saves when a field is committed.

**Seam and tests (dependency category 2, local-substitutable):** `fake_cloud_firestore` is an in-memory `FirebaseFirestore`. `TrainingLog` takes the instance in its constructor, and tests pass the fake. **No repository port and no hand-written in-memory adapter:** there would be only one real adapter, so a port would be a hypothetical seam that doubles the surface for nothing. Tests go through the 7 methods above (rename/merge, garbage collection, prefill across days, month query). The module tests for the previous-day lookup show whether the fake supports `array-contains` combined with `orderBy`. If the fake doesn't support that query, those cases run against the Firestore emulator.

### 3. `account`: sign-in (thin, on purpose)

A `uidProvider` exposes `FirebaseAuth.authStateChanges()` as `Stream<String?>`. The login and register screen calls `FirebaseAuth` directly; three calls don't earn a wrapper. Tests override `uidProvider`. The login screen itself is tested with `firebase_auth_mocks`.

### 4. `app`: bootstrap and routing

- `main` **awaits** `Firebase.initializeApp` before `runApp`. This removes the old app's whole "readiness" class of bugs.
- `ProviderScope` with `firestoreProvider`, `uidProvider` and `trainingLogProvider = TrainingLog(firestore, uid)`. A new `TrainingLog` comes with each signed-in user, so logout works, unlike the old `late final` user.
- go_router: `/login`, `/` (month calendar), `/day/:date`. A redirect on `uidProvider` guards everything but `/login`.

### 5. UI: `calendar` and `day`

- **Calendar:** watches `trainingDates` for the visible month and taps through to `/day/:date`.
- **Day:** watches `day(date)`, applies `domain` edits and calls `save`. "Add exercise" opens a picker over `catalog()` with a free-text field, then calls `addExercise`. The planned and done layout is step 6's open problem and doesn't change any interface here.

## Test plan by seam

| Level | Through | Stand-in |
|---|---|---|
| Unit | `domain` edits, `plannedSets` | none (pure) |
| Module | `TrainingLog` interface | `fake_cloud_firestore` |
| Widget | screens via `ProviderScope` overrides of `firestoreProvider` and `uidProvider`, using the **real** `TrainingLog` | `fake_cloud_firestore` |
| Integration | full app on web/Android | Firebase emulators (Auth + Firestore) |
| Security rules | `firestore.rules`: `users/{uid}/**` only for `request.auth.uid == uid` | Firestore emulator |

Widget tests use the real `TrainingLog` and replace only Firestore, so no fake `TrainingLog` is needed. Mocking `TrainingLog` would test past the seam the app actually depends on.

## Rejected alternatives

- **Granular storage methods** (`addSet`, `updateSetDone`, `setComment`, …, about 12 methods): each one is a thin Firestore update. The interface would be nearly as wide as the implementation, and every new edit would touch storage. With whole-day `save` plus pure edits, new edits only touch `domain`.
- **Repository port + Firestore adapter + in-memory adapter:** two adapters, but the in-memory one would re-implement queries that `fake_cloud_firestore` already provides. Revisit if storage ever moves off Firestore (ADR 0001, "Consequences").
- **Progression inside `TrainingLog`:** this would mix a rule that will change (post-MVP 3 and 4) with the storage code. Keeping it pure isolates it.

## Progression decisions (settled 2026-11-30)

1. ~~"Reps were met"~~ **Settled:** per set, met = done reps ≥ planned reps **and** done weight ≥ planned weight; only met sets get +2.5 kg on the done weight and keep the planned reps (progression never changes reps). A set that was not met repeats last time's planned values unchanged. A set with done but no planned values repeats its done values, with no increase.
2. ~~Order matching~~ **Settled:** the new entry copies all sets of the matched earlier entry, in order, warmups included; extra sets are added by hand and start empty.
