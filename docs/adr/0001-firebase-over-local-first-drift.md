# Firebase Auth + Firestore instead of local-first drift

The tech-stack research (`docs/research/2026-11-tech-stack.md`) recommended local-first storage with drift (SQLite), with PowerSync + Supabase sync added later, because relational training data fits SQLite and gyms often have poor signal. We chose Firebase Auth + Firestore in a new Firebase project instead. The MVP needs the same data on two devices (Android phone and a PC browser) from day one, offline use can wait, and FlutterFire fully supports Android and web. Firestore's own offline persistence covers the later offline step.

## Consequences

- The data is modelled as documents, so relations (training day → exercises → sets) are nested or denormalised by hand, and prefilling planned values needs a query for "the most recent training day before date X".
- The app is tied to Google's platform. Moving to Postgres or SQLite later means migrating the data.
- Firestore security rules must live in the repository from the start; the old repo had none.
