# Herculade

A personal strength-training log: plan and record workouts on calendar days, replacing a paper notebook with one line per set.

## Language

### Days

**Training day**:
A calendar date that has at least one exercise entry, whether or not anything was done yet.
_Avoid_: Workout, session, training (as a noun), training plan

### Exercises

**Exercise**:
A named movement, such as "Squat" or "Pull-up". Renaming it keeps it the same exercise on every training day. No two exercises share a name.
_Avoid_: Lift, movement

**Exercise entry**:
One appearance of an exercise on a training day, holding its sets in order; the same exercise can have several exercise entries on one day.
_Avoid_: Entry, block, slot

**Comment**:
Free text attached to an exercise entry, such as "felt heavy, left knee".
_Avoid_: Note, remark

**Exercise catalog**:
The exercises the user can pick from: every exercise that appears in at least one exercise entry. An exercise leaves the catalog when its last exercise entry is removed.
_Avoid_: Exercise list, library

### Sets

**Set**:
One series of repetitions at one weight, belonging to an exercise entry.
_Avoid_: Row, line

**Warmup set**:
A set that prepares for the working sets and does not count toward progress.
_Avoid_: Ramp set

**Working set**:
A set that counts toward progress.
_Avoid_: Work set, main set

**Reps**:
The number of repetitions in a set.
_Avoid_: Repeats, repetitions

**Weight**:
The load of a set in kilograms; 0 for bodyweight exercises.
_Avoid_: Load, kg

**Planned values**:
The reps and weight intended for a set before it is done.
_Avoid_: Target, goal, plan

**Done values**:
The reps and weight actually lifted in a set.
_Avoid_: Actual, achieved, result

**Progression**:
The rule that derives an exercise entry's planned values from the most recent earlier training day that has the same exercise.
_Avoid_: Increase rule, auto-fill
