# Riverpod for state and dependency injection, not GetX or GetIt

The old app used GetIt as a service locator and had half-migrated to GetX on an unmerged branch. Services looked up their dependencies globally, so tests had to register mocks before constructing a service and often leaked those registrations. We use Riverpod 3 instead. Tests override providers rather than registering mocks globally. We write the providers by hand, because code generation is not worth it just for Riverpod and nothing else in the app needs `build_runner`. GetX has had no stable release in a year, 5.0 has been a release candidate since 2024, and it bundles routing, DI, state and i18n into one package (see `docs/research/2026-11-tech-stack.md`). Routing uses go_router.

## Considered options

- **Plain `ChangeNotifier` / `ValueNotifier` with constructor injection**: no dependency, but you wire everything by hand and get no built-in handling of async state.
- **GetX**: rejected for the maintenance state above, and because the old branch showed it encourages global lookups and leaking workers.
