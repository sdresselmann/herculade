# Firestore backup on the Spark plan (2026-12)

Researched 2026-12-13. The question: how can Herculade back up its Cloud Firestore data at no cost, while the Firebase project stays on Spark? The risk is an app bug that deletes or corrupts history: a whole-day `save` with no entries deletes the day, and a merge rewrites many days (see `docs/module-design.md`). Every fact links to the source that owns it. The Firebase and Google Cloud pages showed no last-updated date. Anything I could not verify is marked **unverified**.

Data volume: `users/{uid}/exercises/{id}` plus `users/{uid}/days/{yyyy-MM-dd}`. That is a few hundred day documents over years, so a full dump is well under 1,000 documents and likely under 1 MB of JSON (estimate, not measured).

## Summary and recommendations

- **Google's managed options all need Blaze.** Managed export/import, scheduled backups and PITR need billing or the Blaze plan. Cloud Storage buckets, where an export would land, are no longer available on Spark either.
- **Reading the data yourself is free.** The Spark quota is 50K document reads per day. A full dump costs about one read per document, so roughly 1–2% of the daily quota. A restore costs one write per document, out of 20K writes per day.
- **Recommendation:** a nightly scheduled GitHub Actions job in a **separate private repository**. It authenticates with Workload Identity Federation as a read-only backup service account, dumps both collection groups to JSON and commits them. Git history then holds every version, and a diff shows what a bug changed. A small restore script, run by hand, writes a chosen snapshot back.

## 1. Managed export, scheduled backups, PITR

| Feature | Works on Spark? | Cost | Restore path | Source |
|---|---|---|---|---|
| Managed export/import (`gcloud firestore export`) | **No.** "Only Google Cloud projects with billing enabled can use the export and import functionality. Firebase projects must be on the Blaze plan to use the managed export and import service." | 1 read per exported document; these reads "will not appear in the usage section of the console". Import is 1 write per document. Plus Cloud Storage for the files | `gcloud firestore import` from a bucket | [export/import](https://firebase.google.com/docs/firestore/manage-data/export-import) |
| Export target bucket | **No.** On Spark "you won't have access to any Cloud Storage buckets (including default buckets)", effective 2026-02-03. The pricing page shows Cloud Storage as "Not applicable" on Spark | n/a | n/a | [Storage FAQ](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024), [pricing](https://firebase.google.com/pricing) |
| Scheduled backups | **No.** "This feature requires the Blaze pricing plan" | Storage per backup; restores billed on backup size; no free usage | Restore always writes to a **new** database (`firebase firestore:databases:restore`). Retention is up to 14 weeks | [backups](https://firebase.google.com/docs/firestore/backups), [Firestore pricing](https://firebase.google.com/docs/firestore/pricing) |
| Point-in-time recovery (PITR) | **No.** "PITR storage doesn't have a free tier and you must have billing enabled" | Billed on average daily DB size; no free tier | Stale reads at a past minute (partial), or clone/export at a timestamp (full). The window is 7 days | [PITR](https://firebase.google.com/docs/firestore/pitr) |

Enabling billing on the Google Cloud project "automatically upgrades" the Firebase project to Blaze ([pricing plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)). So any of these options means leaving Spark.

## 2. Scheduled GitHub Actions job (Admin SDK or REST + WIF)

**Works on Spark: yes (partly unverified).** Server client libraries and the REST API read the database directly. They "bypass all Cloud Firestore Security Rules" and authenticate through IAM instead ([security rules](https://firebase.google.com/docs/firestore/security/get-started)). The reads count as ordinary document reads, which are inside the free quota. **Unverified:** I found no page that says Workload Identity Federation (the IAM Credentials API and STS) works on a Spark project. Issue #13 relies on the same setup, so it settles this first.

**Cost (Firestore):** one read per document returned, with a minimum of one read per query ([Firestore pricing](https://firebase.google.com/docs/firestore/pricing)). Two collection-group queries (`exercises`, `days`) over fewer than 1,000 documents cost fewer than 1,000 reads per run. The daily quota is 50,000 reads and resets around midnight Pacific time ([quotas](https://firebase.google.com/docs/firestore/quotas)).

**Cost (GitHub):**
- Standard runners in public repositories are free. A GitHub Free account gets $12/month of compute and 500 MB of artifact storage for private repositories. Without a payment method, "usage is blocked once you consume the included compute usage", so nothing is charged by surprise ([Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)).
- A one-minute daily job uses about 30 minutes a month (estimate). **Unverified:** I did not check the per-minute rate behind the $12.

**Where to store the JSON:**

| Target | Retention | Visibility | Verdict | Source |
|---|---|---|---|---|
| Workflow artifact | Default 90 days. Configurable 1–90 days in public repos and 1–400 days in private repos, then automatically deleted | Anyone with read access to the repo. **Unverified:** I did not check the exact download rules for artifacts in a public repo | Expires, so it can't be the only copy | [retention settings](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository), [remove artifacts](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/remove-workflow-artifacts) |
| Release asset | No expiry. Each file under 2 GiB, up to 1,000 assets per release, no total size or bandwidth limit | "Anyone with read access to a repository" | Works, but needs a release per snapshot and gives no diffs | [about releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) |
| Commit in a private backup repo | Permanent git history | Only you | **Best:** versioned, diffable, no expiry | — |

**Schedule caveats:** the shortest interval is 5 minutes, runs "can be delayed during periods of high loads", and scheduled workflows run only on the default branch. "In a public repository, scheduled workflows are automatically disabled when no repository activity has occurred in 60 days" ([events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)). That is one more reason to run the job in the private backup repository itself. Its own `GITHUB_TOKEN` with `contents: write` can then push, and no cross-repo token is needed.

**Security:**
- **Use a separate backup service account** with `roles/datastore.viewer` ("Read access to all Firestore resources") ([Firestore IAM](https://docs.cloud.google.com/firestore/docs/security/iam)). Don't reuse the deploy account. Even if the backup job leaks a token, that token can't write or deploy.
- **Restrict the WIF provider** so it issues tokens only to the backup repository, through an attribute condition, as #13 does for the app repository.
- **Grant impersonation narrowly.** google-github-actions/auth needs `id-token: write`, and the pool needs `roles/iam.workloadIdentityUser` on the service account. Direct WIF without a service account is the action's preferred mode, but "not all Google Cloud resources support `principalSet` identities" ([auth README](https://github.com/google-github-actions/auth)). Impersonating a service account is the safe choice here.
- **The dump holds all training data** in plain JSON. It is not encrypted at rest beyond GitHub's own storage. For training logs that seems acceptable; encryption (for example `age`) would be optional.

**Restore path:** a script reads one snapshot's JSON and writes the documents back with the Admin SDK in batched writes. Batched writes are atomic, and the request limit is 10 MiB ([transactions](https://firebase.google.com/docs/firestore/manage-data/transactions)). Run it by hand from the developer machine with the owner's own credentials, so no CI identity ever holds write access for restores. Restoring a single day means picking that file or entry. A full restore of a few hundred documents uses well under the 20K writes/day quota. The restore must keep the catalog invariants: an exercise exists exactly while a day references it.

**Effort:** small. One workflow file, one script of about 30–50 lines, one service account and one WIF provider. The restore script is about the same size again.

## 3. In-app export and import

**Works on Spark: yes.** The app reads its own data through the client SDK under the existing security rules. That costs the same one read per document, inside the quota ([Firestore pricing](https://firebase.google.com/docs/firestore/pricing)).

- **Cost:** free.
- **Restore path:** an in-app import writes the JSON back. That import is new write code, and it could itself have the kind of bug the backup is meant to guard against. It must also keep the catalog invariants.
- **Effort:** medium. It needs export UI, file saving on web (a browser download) and on Android (a share sheet or file picker), import UI, validation and tests. **Unverified:** I did not research which Flutter packages to use for file save and pick.
- **Security:** no new credentials, because the rules already restrict data to the owner. The exported file ends up wherever the user saves it.
- **Weakness:** the backup only exists if the user remembers to take it.

## 4. Soft delete or history in the data model

**Works on Spark: yes.** It is ordinary documents and writes.

| Variant | What it covers | Cost | Downsides |
|---|---|---|---|
| Soft delete (`deleted: true` instead of deleting the day) | Accidental day deletion only | 1 write instead of 1 delete | It doesn't cover corruption, such as a merge rewriting days wrongly. Every query and the catalog clean-up must filter deleted days. The day keeps occupying its `yyyy-MM-dd` ID |
| History subcollection (`days/{id}/versions/{ts}` written before each change) | Deletion **and** corruption, per document, with zero lag | About double the writes per save. A merge touching N days writes 2N | A real change to the `TrainingLog` module. Deleting a day doesn't delete its subcollections ([delete data](https://firebase.google.com/docs/firestore/manage-data/delete-data)), so history survives, but it needs its own clean-up. Rules can make versions append-only (`allow create`, no `update`/`delete`), so a client bug can't erase them |

**Restore path:** you restore by hand or with a small script that copies a version back. **Weakness:** it lives in the same database and is written by the same code. A bug in the history write, or a bug that bypasses it, defeats it. It complements an off-site copy but doesn't replace one.

## 5. Free quotas that matter

| Quota (Spark, Standard edition) | Limit | Relevance | Source |
|---|---|---|---|
| Stored data | 1 GiB | History subcollections add to it; still tiny | [quotas](https://firebase.google.com/docs/firestore/quotas), [pricing](https://firebase.google.com/pricing) |
| Document reads | 50,000 per day | A full dump is under 1,000 reads | same |
| Document writes | 20,000 per day | A full restore is under 1,000 writes | same |
| Document deletes | 20,000 per day | — | same |
| Outbound data transfer | 10 GiB per month | A dump of about 1 MB is negligible | same |
| Reset | "around midnight Pacific time" | — | [quotas](https://firebase.google.com/docs/firestore/quotas) |
| Minimum charge | 1 read per query, even if it returns nothing | Negligible | [Firestore pricing](https://firebase.google.com/docs/firestore/pricing) |

When a Spark quota is exceeded, the pricing-plans page says usage of the product "will be shut off for the remainder of that month". The Firestore quotas themselves are daily. **Unverified:** I could not confirm which applies to Firestore: a daily or a monthly shut-off.

## Recommendation (best first)

1. **Nightly GitHub Actions dump into a private backup repository.** This is the only free option that is off-site and automatic, and that is versioned without expiry. It uses a read-only backup service account through WIF (no keys) and commits `exercises.json` and `days.json`, so git history plus diffs show exactly what a bug changed. Add a manual restore script. It costs nothing on Spark, uses about 2% of the read quota, and takes small effort. It depends on WIF working on Spark (**unverified**, but #13 needs the same).
2. **Optional: an append-only history subcollection for days**, only if losing up to one day of changes between nightly dumps matters. It doubles writes and lives in the same database, so it adds to option 1 rather than replacing it.
3. **In-app JSON export (no import at first).** This is a manual fallback the user can take before a risky action such as a merge. Restore would go through the script from option 1. Medium effort, and it depends on the user remembering.
4. **Soft delete.** It covers only deletion, not corruption, and makes every query filter. Not worth it if option 1 exists.
5. **Managed export, scheduled backups or PITR.** These need Blaze. If the project ever moves to Blaze anyway, scheduled daily backups are the lowest-effort managed choice. A restore goes to a new database, though, and I didn't check the prices.

## Not verified / gaps

- Whether Workload Identity Federation and service account impersonation work on a Spark project. No primary source says so either way.
- Whether Firestore on Spark shuts off for the rest of the day or the rest of the month after a quota is exceeded. The two Firebase pages differ.
- The GitHub Actions per-minute price behind the $12 included compute, and the exact download rules for artifacts in public repositories.
- The current visibility of the `herculade` repository. I did not check it; it matters only if artifacts were stored there.
- The Blaze prices for backups, PITR and restore. The Firebase pages link to Google Cloud pricing, which I didn't fetch.
- Which Flutter packages to use for file save and pick on web and Android.
- That Cloud Functions (a scheduled function as an alternative to GitHub Actions) need Blaze. It is widely stated, but I didn't fetch the source, so it is left out of the comparison.

## Sources

- Firebase / Firestore: [export and import](https://firebase.google.com/docs/firestore/manage-data/export-import), [scheduled backups](https://firebase.google.com/docs/firestore/backups), [PITR](https://firebase.google.com/docs/firestore/pitr), [quotas](https://firebase.google.com/docs/firestore/quotas), [Firestore pricing](https://firebase.google.com/docs/firestore/pricing), [Firebase pricing](https://firebase.google.com/pricing), [pricing plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans), [Storage billing changes FAQ](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024), [security rules get started](https://firebase.google.com/docs/firestore/security/get-started), [delete data](https://firebase.google.com/docs/firestore/manage-data/delete-data), [transactions and batched writes](https://firebase.google.com/docs/firestore/manage-data/transactions)
- Google Cloud: [Firestore IAM](https://docs.cloud.google.com/firestore/docs/security/iam), [google-github-actions/auth](https://github.com/google-github-actions/auth)
- GitHub: [events that trigger workflows (schedule)](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows), [Actions settings and retention](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository), [remove workflow artifacts](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/remove-workflow-artifacts), [Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions), [about releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
