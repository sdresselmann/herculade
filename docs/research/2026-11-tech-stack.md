# Tech stack research for the Herculade rewrite (2026-11)

Researched 2026-11-30 for step 2 of the plan in [Old repo analysis](https://github.com/sdresselmann/herculade/wiki/Old-repo-analysis) (sections 6–7). Every fact links to the source that owns it. Version numbers and pub.dev scores come from the pub.dev JSON API (`https://pub.dev/api/packages/<name>` and `/score`) and the GitHub REST API, both queried on 2026-11-30. Anything I could not verify is marked **unverified**.

## Summary and recommendations

- **Platform baseline:** Flutter **3.50.1** with Dart **3.14**, `firebase_core` **5.2.0**, `cloud_firestore` **7.2.0**, `firebase_auth` **7.1.0**. The FlutterFire packages need Dart ^3.12 and Flutter >=3.44. On Android: minSdk 24, AGP >= 9.1.1, Gradle >= 9.3.1, Kotlin >= 2.4.10, JDK 17. On Apple: iOS 15, and macOS 12 (Flutter's own minimum, which is stricter than Firebase's macOS 11).
- **Migrating the old code isn't worth it.** Since 3.19, Flutter has shipped 10 stable feature releases. Firebase has had 3 major versions per package (new native SDK baselines, removed deprecated APIs). Android now uses AGP 9 with built-in Kotlin, and Material is moving to a standalone `material_ui` package. This supports the "start new" verdict.
- **Storage:** go **local-first with drift (SQLite)** as the source of truth. Relational data fits it, offline writes are always local, there is no backend cost or lock-in, and drift has 160/160 pub points and is a Flutter Favorite. If you need sync later, add **PowerSync + Supabase**. Sync is server-authoritative and uses per-field last-write-wins. Both free tiers fit a hobby app, but they pause after one week of inactivity. Both server sides are open source and can be self-hosted. The `drift_sqlite_async` bridge is still beta. Firestore is the easiest offline story, but its data is a document model with document-level last-write-wins. PocketBase is pre-1.0, has no offline sync, and its GitHub repo has been archived (moved elsewhere).
- **State/DI:** **Riverpod 3.x** (`flutter_riverpod` 3.5.0). Riverpod's own docs say codegen is optional and "probably not worth it" just for Riverpod. drift already needs `build_runner`, though, so `riverpod_generator` 4.0.10 is a reasonable choice. Pick one style and stick to it.
- **Routing:** **go_router** 18.1.4, published by flutter.dev, with frequent releases. It is officially "feature-complete": bug fixes and stability only, no new features planned. That is fine for this app.
- **Drop GetX:** the last stable release (4.7.3) is a year old, 5.0 has been a release candidate since at least 2024, and the repo has about 1,077 open issues.

## 1. Versions and platform requirements

### Current stable versions

| Component | Version | Released | Source |
|---|---|---|---|
| Flutter | 3.50.1 (3.50.0 on 2026-11-11) | 2026-11-20 | [Flutter release manifest](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json), [release notes](https://docs.flutter.dev/release/release-notes) |
| Dart | 3.14.1 standalone; Flutter 3.50.x bundles 3.14.0 | 2026-11-17 | [Dart stable VERSION](https://storage.googleapis.com/dart-archive/channels/stable/release/latest/VERSION), [Flutter release manifest](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json) |
| firebase_core | 5.2.0 (sdk ^3.12.0, flutter >=3.44.0) | 2026-11-16 | [pub.dev](https://pub.dev/packages/firebase_core) |
| cloud_firestore | 7.2.0 (depends on firebase_core ^5.1.0) | 2026-11-16 | [pub.dev](https://pub.dev/packages/cloud_firestore) |
| firebase_auth | 7.1.0 | 2026-11-16 | [pub.dev](https://pub.dev/packages/firebase_auth) |

### Minimum platform requirements (new Flutter 3.50 app + Firebase)

| Item | Minimum / default | Source |
|---|---|---|
| Android minSdk | 24 (Flutter default and warn threshold; below 23 is an error). FlutterFire also uses `minSdk=24`, JDK 17. Firebase setup: "API level 24 (Nougat) or higher" | [Flutter `gradle_utils.dart`](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/lib/src/android/gradle_utils.dart), [DependencyVersionChecker.kt](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt), [FlutterFire local-config.gradle](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/android/local-config.gradle), [Firebase Flutter setup](https://firebase.google.com/docs/flutter/setup) |
| compileSdk / targetSdk | 36 / 36 (template) | [gradle_utils.dart](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/lib/src/android/gradle_utils.dart) |
| Android Gradle Plugin | Template 9.3.1; warns below 9.3.1, errors below 9.1.1 | [gradle_utils.dart](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/lib/src/android/gradle_utils.dart), [DependencyVersionChecker.kt](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt) |
| Gradle | Template 9.5.0; warns below 9.5.0, errors below 9.3.1 | same |
| Kotlin (KGP) | Template 2.4.20; warns below 2.4.20, errors below 2.4.10. Since 3.44, projects migrate to AGP's built-in Kotlin | same; [breaking changes: built-in Kotlin](https://docs.flutter.dev/release/breaking-changes) |
| JDK | 17 (warn and error threshold); app template sets Java/JVM target 17 | [DependencyVersionChecker.kt](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt), [app template build.gradle.kts](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/templates/app/android-kotlin.tmpl/app/build.gradle.kts.tmpl) |
| iOS deployment target | 15 (Flutter supports 15–27; Firebase requires iOS 15; firebase_core podspec/SPM `15.0`) | [Flutter supported platforms](https://docs.flutter.dev/reference/supported-platforms), [Firebase setup](https://firebase.google.com/docs/flutter/setup), [firebase_core Package.swift](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/ios/firebase_core/Package.swift) |
| macOS deployment target | **12** in practice. Flutter supports Monterey (12) and later; Firebase lists macOS 11. macOS 27 requires Apple Silicon, and Intel Macs are being phased out | [Flutter supported platforms](https://docs.flutter.dev/reference/supported-platforms), [Firebase setup](https://firebase.google.com/docs/flutter/setup), [firebase_core macOS Package.swift](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/macos/firebase_core/Package.swift) |

The Flutter docs don't state AGP, Gradle, Kotlin or JDK minimums ([Android setup](https://docs.flutter.dev/platform-integration/android/setup)). The values above come from the Flutter tool source on the `stable` branch.

### Breaking changes since Flutter 3.19 / firebase_core ^2 / cloud_firestore ^4 / firebase_auth ^4 (brief)

- **Flutter 3.22–3.50** ([breaking changes index](https://docs.flutter.dev/release/breaking-changes)): deprecated APIs removed after 3.19, `MaterialState` renamed to `WidgetState`, v1 Android embedding removed (3.29), edge-to-edge default (3.27), `PopScope` generics and Navigator page API changes (3.24), UISceneDelegate adoption on iOS (3.38), built-in Kotlin migration (3.44), migration to standalone `material_ui`/`cupertino_ui` packages (3.50), plus several Material 3 token and theme changes.
- **firebase_core 3 → 5**: 3.0.0 raised the iOS target to 13 and Android minSdk to 21 (auth: 23). 4.0.0 moved to Firebase iOS SDK 12 and Android BoM 34. 5.0.0 moved to iOS SDK 13 and Android BoM 35 ([CHANGELOG](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/CHANGELOG.md)).
- **cloud_firestore 5 → 7**: the same SDK bumps, and 6.0.0 removed deprecated functions ([CHANGELOG](https://github.com/firebase/flutterfire/blob/main/packages/cloud_firestore/cloud_firestore/CHANGELOG.md)).
- **firebase_auth 5 → 7**: deprecated APIs removed in 5.0.0 and 6.0.0, plus the same SDK bumps ([CHANGELOG](https://github.com/firebase/flutterfire/blob/main/packages/firebase_auth/firebase_auth/CHANGELOG.md)).

## 2. Storage comparison

The data is relational (plans → days → exercises → sets → workout history), the app must work offline in gyms, and it should run on a free or hobby tier.

| | (a) Cloud Firestore | (b) Supabase (Postgres) | (c) drift (SQLite), local only | (c+) drift + PowerSync (+ Supabase) | PocketBase |
|---|---|---|---|---|---|
| **Offline writes** | Yes. Writes are queued and synced on reconnect. Persistence is on by default on Android/Apple and off by default on web. The cache is 100 MB by default ([docs](https://firebase.google.com/docs/firestore/manage-data/enable-offline)) | No built-in offline layer in `supabase_flutter`. Supabase points to Brick ([Supabase blog](https://supabase.com/blog/offline-first-flutter-apps)) or PowerSync ([partner page](https://supabase.com/partners/catalog/powersync)) | Always: the local DB is the source of truth ([drift](https://drift.simonbinder.eu/)) | Yes. Local writes go to an upload queue, and `uploadData()` sends them to Supabase when online ([guide](https://docs.powersync.com/integration-guides/supabase-+-powersync)) | Not covered in the docs ([FAQ](https://pocketbase.io/faq/)). The SDK is an online REST/realtime client |
| **Conflict handling** | "Last write wins" per document ([docs](https://firebase.google.com/docs/firestore/manage-data/enable-offline)) | n/a (online) | n/a (single device) | Server-authoritative. By default, per-field last-write-wins and deletes win. The backend can reject or customise writes ([docs](https://docs.powersync.com/handling-writes/handling-update-conflicts)) | n/a |
| **Data model fit** | Document store. Joins and relations must be modelled by hand (denormalisation, subcollections) | Full Postgres (relations, FKs, SQL) | SQLite: tables, FKs, type-safe queries, `watch()` streams, migration helpers ([drift](https://drift.simonbinder.eu/)) | SQLite on device, Postgres on the server | SQLite-backed collections with relations ([README](https://github.com/pocketbase/pocketbase)) |
| **Free tier** | Spark: 1 GiB stored, 50K reads/day, 20K writes/day, 20K deletes/day, 10 GiB/month egress ([quotas](https://firebase.google.com/docs/firestore/quotas), [pricing](https://firebase.google.com/pricing)) | Free: 500 MB DB, 50K MAU, 5 GB egress, 1 GB files, 2 active projects; **paused after 1 week of inactivity**; Pro from $25/month ([pricing](https://supabase.com/pricing)) | Free (no server) | PowerSync Free: 2 GB synced/month, 500 MB hosted, 50 peak concurrent clients; **deactivated after 1 week of inactivity** (the page also says 2 weeks elsewhere); Pro from $49/month ([pricing](https://www.powersync.com/pricing)). Plus the Supabase free tier | Free software, but you host it yourself (VPS or cloud free tiers) ([FAQ](https://pocketbase.io/faq/)) |
| **Auth** | Firebase Auth: 50K MAU on Spark; phone auth not on Spark ([pricing](https://firebase.google.com/pricing)) | Supabase Auth, 50K MAU free ([pricing](https://supabase.com/pricing)) | None needed | Supabase Auth JWTs are accepted directly ([guide](https://docs.powersync.com/integration-guides/supabase-+-powersync)) | Email/password and OAuth2 (Google, GitHub, …) ([home](https://pocketbase.io/)) |
| **Lock-in / self-hosting** | Proprietary Google service; no self-hosting | Self-hostable via Docker Compose, without branching, managed backups or the Management API ([docs](https://supabase.com/docs/guides/self-hosting)) | None; a plain SQLite file | PowerSync Open Edition can be self-hosted ([pricing](https://www.powersync.com/pricing)); `powersync-service` is Apache-2.0 on GitHub ([repo](https://github.com/powersync-ja/powersync-service)). Its sources: Postgres, MongoDB, MySQL (beta), SQL Server (beta) ([overview](https://docs.powersync.com/intro/powersync-overview)) | MIT, self-hosted only, single server (vertical scaling) ([FAQ](https://pocketbase.io/faq/)). Pre-1.0: "full backward compatibility is not guaranteed" ([README](https://github.com/pocketbase/pocketbase)) |

### Flutter package maturity (pub.dev / GitHub, 2026-11-30)

| Package | Version | Last release | Publisher | Likes | Points | Notes |
|---|---|---|---|---|---|---|
| [cloud_firestore](https://pub.dev/packages/cloud_firestore) | 7.2.0 | 2026-11-16 | firebase.google.com | 3,783 | 150/160 | Flutter Favorite |
| [firebase_auth](https://pub.dev/packages/firebase_auth) | 7.1.0 | 2026-11-16 | firebase.google.com | 4,304 | 160/160 | Flutter Favorite |
| [supabase_flutter](https://pub.dev/packages/supabase_flutter) | 2.18.3 | 2026-10-12 | supabase.io | 992 | 150/160 | MIT ([repo](https://github.com/supabase/supabase-flutter)) |
| [drift](https://pub.dev/packages/drift) | 2.35.4 | 2026-11-08 | simonbinder.eu | 2,497 | 160/160 | Flutter Favorite; MIT ([repo](https://github.com/simolus3/drift)) |
| [drift_flutter](https://pub.dev/packages/drift_flutter) | 0.3.1 | 2026-07-11 | simonbinder.eu | 71 | 160/160 | Current setup uses `drift` + `drift_flutter` + `drift_dev` + `build_runner` ([setup](https://drift.simonbinder.eu/setup/)). `sqlite3_flutter_libs` is now `0.6.0+eol` ([pub.dev](https://pub.dev/packages/sqlite3_flutter_libs)) |
| [powersync](https://pub.dev/packages/powersync) | 2.6.2 | 2026-11-16 | powersync.com | 159 | 160/160 | drift bridge `drift_sqlite_async` is **beta** ([docs](https://docs.powersync.com/client-sdks/orms/flutter-orm-support)) |
| [pocketbase](https://pub.dev/packages/pocketbase) | 0.26.0 | 2026-11-11 | pocketbase.io | 292 | 160/160 | The server's GitHub repo is **archived** and its README says it moved to `ganigeorgiev.com/pocketbase/pocketbase`; last GitHub release v0.40.6 (2026-10-23), while the FAQ shows v0.43.0 ([repo](https://github.com/pocketbase/pocketbase), [FAQ](https://pocketbase.io/faq/)) |

Other options I found: Brick (`brick_offline_first_with_supabase`), described on the Supabase blog, and ElectricSQL, a Supabase partner with no Flutter SDK listed ([partner page](https://supabase.com/partners/electricsql)). I didn't evaluate either in depth. Firebase SQL Connect (Data Connect, Postgres) only has a 3-month Cloud SQL trial on Spark ([pricing](https://firebase.google.com/pricing)), so it doesn't fit a free hobby setup.

### Recommendation

Use **drift as the local source of truth**, and design the schema to be sync-ready (UUID primary keys, `updated_at`, soft deletes).

- It fits relational training data best.
- Offline is the default, not a cache mode.
- It has no running cost and no lock-in, and drift is the most mature of these packages.

Ship single-device first. If multi-device sync or backup becomes a requirement, add **PowerSync with Supabase** (Postgres + Auth):

- It plugs into the existing SQLite layer.
- Its conflict model (server-authoritative, per-field LWW) is enough for one user's own data.
- Both server sides can be self-hosted if the free tiers' one-week inactivity pause gets annoying.

Pick Firestore only if minimal setup matters more than the data model. Its offline writes work well, but relations and history queries would have to be modelled as documents.

## 3. State management, DI, routing

| Package | Version | Last release | Publisher | Likes / points | Status |
|---|---|---|---|---|---|
| [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) | 3.5.0 | 2026-11-06 | dash-overflow.net | 2,921 / 140 | Active; 146 open issues ([repo](https://github.com/rrousselGit/riverpod)) |
| [riverpod_generator](https://pub.dev/packages/riverpod_generator) | 4.0.10 | 2026-11-06 | dash-overflow.net | 438 / 130 | Optional codegen |
| [go_router](https://pub.dev/packages/go_router) | 18.1.4 | 2026-11-09 | flutter.dev | 5,804 / 150 | "feature-complete"; releases roughly every 1–2 weeks (18.1.0–18.1.4 between 2026-10-14 and 2026-11-09) |
| [get](https://pub.dev/packages/get) (GetX) | 4.7.3 stable; 5.0.0-release-candidate-9.3.3 (2026-06-03) | 2025-11-24 (stable) | getx.site | 15,606 / 140 | 1,077 open issues, 115 open PRs ([GitHub search](https://github.com/jonataslaw/getx/issues)); last commit 2026-10-31 |

- **Riverpod 3**: adds automatic retry, `Ref.mounted`, a single unified `Ref`, and experimental offline persistence and mutations. `StateProvider`, `StateNotifierProvider` and `ChangeNotifierProvider` moved to `legacy.dart` ([what's new](https://riverpod.dev/docs/whats_new)).
- **Codegen vs. none**: the docs say codegen is "completely optional". Riverpod "embraces code generation and recommends using it", but only "if you already use code-generation for other things"; it is "probably not worth it to start using it just for Riverpod" and "still fairly slow". Dart macros, which codegen was meant to bridge, "have been cancelled" ([about code generation](https://riverpod.dev/docs/concepts/about_code_generation)).
- **go_router**: "This package is considered feature-complete… primary focus will be on addressing bug fixes and ensuring stability… active feature development is not currently planned". Community contributions are welcome. It lives in [flutter/packages](https://github.com/flutter/packages/tree/main/packages/go_router) ([pub.dev](https://pub.dev/packages/go_router)).
- **GetX**: the last stable release was a year ago, 5.0 has been in release candidates since at least 2024-08, and the issue backlog is large (sources above).

**Recommendation:** use Riverpod 3 for state and DI. Providers replace GetIt, and tests override providers instead of registering mocks in a locator. drift already brings `build_runner`, so `riverpod_generator` costs little extra, but plain `Notifier`/`AsyncNotifier` providers are equally supported. Use go_router for routing; "feature-complete" means stable, and that is acceptable. Don't use GetX.

## Not verified / gaps

- Flutter release notes give no release dates. Dates come from the Flutter release manifest instead.
- The Firebase docs list macOS 11, but Flutter requires macOS 12. The effective minimum is 12.
- I didn't check the PowerSync Open Edition licence beyond the GitHub API's Apache-2.0 label for `powersync-service`. The `powersync.dart` repo reports no SPDX licence via the API. The PowerSync pricing page is inconsistent about inactivity (1 week vs. 2 weeks).
- Supabase has no official docs page for Flutter offline writes. The Brick approach is documented only on Supabase's own blog, which is first-party but not docs.
- Firestore Blaze per-operation prices: the Firebase pricing page links to Google Cloud pricing, which I didn't fetch.
- I didn't verify the new PocketBase repo location (`ganigeorgiev.com`) beyond the README notice.

## Sources

- Flutter: [release notes](https://docs.flutter.dev/release/release-notes), [release manifest](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json), [supported platforms](https://docs.flutter.dev/reference/supported-platforms), [Android setup](https://docs.flutter.dev/platform-integration/android/setup), [breaking changes](https://docs.flutter.dev/release/breaking-changes), [gradle_utils.dart](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/lib/src/android/gradle_utils.dart), [DependencyVersionChecker.kt](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt), [app template](https://github.com/flutter/flutter/blob/stable/packages/flutter_tools/templates/app/android-kotlin.tmpl/app/build.gradle.kts.tmpl)
- Dart: [stable VERSION](https://storage.googleapis.com/dart-archive/channels/stable/release/latest/VERSION)
- Firebase: [Flutter setup](https://firebase.google.com/docs/flutter/setup), [Firestore offline](https://firebase.google.com/docs/firestore/manage-data/enable-offline), [Firestore quotas](https://firebase.google.com/docs/firestore/quotas), [pricing](https://firebase.google.com/pricing), FlutterFire changelogs: [core](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/CHANGELOG.md), [firestore](https://github.com/firebase/flutterfire/blob/main/packages/cloud_firestore/cloud_firestore/CHANGELOG.md), [auth](https://github.com/firebase/flutterfire/blob/main/packages/firebase_auth/firebase_auth/CHANGELOG.md), [local-config.gradle](https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core/android/local-config.gradle)
- Supabase: [pricing](https://supabase.com/pricing), [self-hosting](https://supabase.com/docs/guides/self-hosting), [Brick blog post](https://supabase.com/blog/offline-first-flutter-apps), [PowerSync partner](https://supabase.com/partners/catalog/powersync), [ElectricSQL partner](https://supabase.com/partners/electricsql)
- PowerSync: [pricing](https://www.powersync.com/pricing), [overview](https://docs.powersync.com/intro/powersync-overview), [conflicts](https://docs.powersync.com/handling-writes/handling-update-conflicts), [Supabase guide](https://docs.powersync.com/integration-guides/supabase-+-powersync), [Flutter ORM support](https://docs.powersync.com/client-sdks/orms/flutter-orm-support), [powersync-service](https://github.com/powersync-ja/powersync-service)
- drift: [home](https://drift.simonbinder.eu/), [setup](https://drift.simonbinder.eu/setup/), [repo](https://github.com/simolus3/drift)
- PocketBase: [home](https://pocketbase.io/), [FAQ](https://pocketbase.io/faq/), [repo](https://github.com/pocketbase/pocketbase)
- Riverpod: [what's new](https://riverpod.dev/docs/whats_new), [about code generation](https://riverpod.dev/docs/concepts/about_code_generation), [repo](https://github.com/rrousselGit/riverpod)
- pub.dev: [firebase_core](https://pub.dev/packages/firebase_core), [cloud_firestore](https://pub.dev/packages/cloud_firestore), [firebase_auth](https://pub.dev/packages/firebase_auth), [supabase_flutter](https://pub.dev/packages/supabase_flutter), [drift](https://pub.dev/packages/drift), [drift_flutter](https://pub.dev/packages/drift_flutter), [sqlite3_flutter_libs](https://pub.dev/packages/sqlite3_flutter_libs), [powersync](https://pub.dev/packages/powersync), [pocketbase](https://pub.dev/packages/pocketbase), [flutter_riverpod](https://pub.dev/packages/flutter_riverpod), [riverpod_generator](https://pub.dev/packages/riverpod_generator), [go_router](https://pub.dev/packages/go_router), [get](https://pub.dev/packages/get)
- GetX: [repo / issues](https://github.com/jonataslaw/getx/issues)
