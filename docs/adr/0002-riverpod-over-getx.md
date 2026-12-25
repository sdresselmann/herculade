# Riverpod for state and dependency injection, not GetX or GetIt

The old app used GetIt as a service locator and had half-migrated to GetX on an unmerged branch. Services looked up their dependencies globally, so tests had to register mocks before constructing a service and often leaked those registrations. We use Riverpod 3 instead. Tests override providers rather than registering mocks globally. GetX has had no stable release in a year, 5.0 has been a release candidate since 2024, and it bundles routing, DI, state and i18n into one package (see `docs/research/2026-11-tech-stack.md`). Routing uses go_router.

We write the providers by hand instead of generating them with `riverpod_generator`. The generator saves boilerplate, but it needs `build_runner`: an extra build step after every provider change, more dev dependencies to keep compatible, and generated files to maintain. The module design has only three providers, each a few lines long, so the savings do not cover that cost. drift would have needed `build_runner` anyway, but ADR 0001 chose Firebase instead. Revisit this if the number of providers grows a lot or another package needs `build_runner`.

## Considered options

- **Plain `ChangeNotifier` / `ValueNotifier` with constructor injection**: no dependency, but you wire everything by hand and get no built-in handling of async state.
- **GetX**: rejected for the maintenance state above, and because the old branch showed it encourages global lookups and leaking workers.
