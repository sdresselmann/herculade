import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options_dev.dart' as dev;
import 'firebase_options_prod.dart' as prod;

// The `demo-` prefix lets the Firebase CLI run without a login or a real project.
const _localProjectId = 'demo-herculade';

const authEmulatorPort = 9099;
const firestoreEmulatorPort = 8080;

// Inside the Android emulator, localhost is the emulator itself; 10.0.2.2 is the host machine.
const emulatorHostOnAndroid = '10.0.2.2';

typedef BackendConfig = ({FirebaseOptions options, String? emulatorHost});

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

Future<void> connectToFirebase(String env) async {
  final config = _backendConfigForThisDevice(env);
  await Firebase.initializeApp(options: config.options);
  if (config.emulatorHost case final host?) {
    await _useLocalEmulators(host);
  }
}

BackendConfig _backendConfigForThisDevice(String env) => selectBackendConfig(
  env,
  isAndroid: _isAndroidApp,
  dev: dev.DefaultFirebaseOptions.currentPlatform,
  prod: prod.DefaultFirebaseOptions.currentPlatform,
);

bool get _isAndroidApp =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> _useLocalEmulators(String host) async {
  await FirebaseAuth.instance.useAuthEmulator(host, authEmulatorPort);
  FirebaseFirestore.instance.useFirestoreEmulator(host, firestoreEmulatorPort);
}

BackendConfig selectBackendConfig(
  String env, {
  required bool isAndroid,
  required FirebaseOptions dev,
  required FirebaseOptions prod,
}) => switch (env) {
  'local' => (
    options: dev.copyWith(projectId: _localProjectId),
    emulatorHost: _emulatorHost(isAndroid: isAndroid),
  ),
  'dev' => (options: dev, emulatorHost: null),
  'prod' => (options: prod, emulatorHost: null),
  _ => throw StateError(
    'ENV is "$env", expected local, dev or prod. '
    'Run with --dart-define-from-file=config/local.json.',
  ),
};

String _emulatorHost({required bool isAndroid}) =>
    isAndroid ? emulatorHostOnAndroid : 'localhost';
