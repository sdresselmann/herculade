import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/backend.dart';

FirebaseOptions _options(String projectId) => FirebaseOptions(
  apiKey: 'key',
  appId: 'app',
  messagingSenderId: 'sender',
  projectId: projectId,
);

const _greetingField = 'text';

final _greetingProvider = StreamProvider<String>(
  (ref) =>
      _greetingDocument(ref.watch(firestoreProvider))
          .snapshots()
          .map((snapshot) => snapshot.data()![_greetingField] as String),
);

DocumentReference<Map<String, dynamic>> _greetingDocument(
  FirebaseFirestore firestore,
) => firestore.collection('probe').doc('greeting');

class _GreetingText extends ConsumerWidget {
  const _GreetingText();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Text(
    ref.watch(_greetingProvider).value ?? '',
    textDirection: TextDirection.ltr,
  );
}

void main() {
  final dev = _options('herculade-dev');
  final prod = _options('herculade-prod');

  BackendConfig pickConfigFor(String env, {required bool isAndroid}) =>
      selectBackendConfig(env, isAndroid: isAndroid, dev: dev, prod: prod);

  test('local on the web uses the demo project and emulators on localhost', () {
    final config = pickConfigFor('local', isAndroid: false);

    expect(config.options, dev.copyWith(projectId: localProjectId));
    expect(config.emulatorHost, 'localhost');
  });

  test(
    'local on Android uses the demo project and the Android emulator host',
    () {
      final config = pickConfigFor('local', isAndroid: true);

      expect(config.options, dev.copyWith(projectId: localProjectId));
      expect(config.emulatorHost, emulatorHostOnAndroid);
    },
  );

  test('dev on the web uses the dev project and no emulator', () {
    final config = pickConfigFor('dev', isAndroid: false);

    expect(config.options, dev);
    expect(config.emulatorHost, isNull);
  });

  test('dev on Android uses the dev project and no emulator', () {
    final config = pickConfigFor('dev', isAndroid: true);

    expect(config.options, dev);
    expect(config.emulatorHost, isNull);
  });

  test('prod on the web uses the prod project and no emulator', () {
    final config = pickConfigFor('prod', isAndroid: false);

    expect(config.options, prod);
    expect(config.emulatorHost, isNull);
  });

  test('prod on Android uses the prod project and no emulator', () {
    final config = pickConfigFor('prod', isAndroid: true);

    expect(config.options, prod);
    expect(config.emulatorHost, isNull);
  });

  for (final env in ['', 'staging']) {
    test('ENV "$env" stops with the value and the missing argument', () {
      expect(
        () => pickConfigFor(env, isAndroid: false),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('ENV is "$env"'),
              contains('--dart-define-from-file=config/local.json'),
            ),
          ),
        ),
      );
    });
  }

  test('the emulator ports match firebase.json', () {
    final firebaseJson =
        jsonDecode(File('firebase.json').readAsStringSync()) as Map;
    final emulators = firebaseJson['emulators'] as Map;

    expect(emulators['auth'], containsPair('port', authEmulatorPort));
    expect(emulators['firestore'], containsPair('port', firestoreEmulatorPort));
  });

  test('the local project ID matches the default project in .firebaserc', () {
    final firebaserc =
        jsonDecode(File('.firebaserc').readAsStringSync()) as Map;

    expect(firebaserc['projects'], containsPair('default', localProjectId));
  });

  testWidgets('a widget reads a document from the overridden Firestore', (
    tester,
  ) async {
    const greeting = 'Hallo aus dem Fake';
    final firestore = FakeFirebaseFirestore();
    await _greetingDocument(firestore).set({_greetingField: greeting});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [firestoreProvider.overrideWithValue(firestore)],
        child: const _GreetingText(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(greeting), findsOneWidget);
  });
}
