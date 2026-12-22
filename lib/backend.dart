import 'package:firebase_core/firebase_core.dart';

/// The project ID of the local emulators (`.firebaserc`, alias `default`).
/// The `demo-` prefix makes the Firebase CLI run without a login or a real project.
const localProjectId = 'demo-herculade';

/// The Firebase backend a build talks to, picked by `ENV` from `config/<env>.json`.
typedef Backend = ({FirebaseOptions options, String? emulatorHost});

/// Maps the value of `ENV` and the platform to the backend (ADR 0003).
///
/// `local` uses the dev options under [localProjectId] and the emulators, which
/// run in WSL: Chrome reaches them as `localhost`, the Android emulator as
/// `10.0.2.2`, its alias for the Windows host.
Backend backendFor(
  String env, {
  required bool isAndroid,
  required FirebaseOptions dev,
  required FirebaseOptions prod,
}) => switch (env) {
  'local' => (
    options: dev.copyWith(projectId: localProjectId),
    emulatorHost: isAndroid ? '10.0.2.2' : 'localhost',
  ),
  'dev' => (options: dev, emulatorHost: null),
  'prod' => (options: prod, emulatorHost: null),
  _ => throw StateError(
    'ENV is "$env", expected local, dev or prod. '
    'Run with --dart-define-from-file=config/local.json.',
  ),
};
