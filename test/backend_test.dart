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

final _greetingProvider = StreamProvider<String>(
  (ref) =>
      _greetingDocument(ref.watch(firestoreProvider))
          .snapshots()
          .map((snapshot) => snapshot.data()!['text'] as String),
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

  Backend pick(String env, {required bool isAndroid}) =>
      backendFor(env, isAndroid: isAndroid, dev: dev, prod: prod);

  for (final isAndroid in [false, true]) {
    final platform = isAndroid ? 'Android' : 'web';

    test('local on $platform uses the emulators under the demo project', () {
      final backend = pick('local', isAndroid: isAndroid);

      expect(backend.options.projectId, localProjectId);
      expect(backend.options.apiKey, dev.apiKey);
      expect(backend.emulatorHost, isAndroid ? '10.0.2.2' : 'localhost');
    });

    test('dev on $platform uses the dev project and no emulator', () {
      final backend = pick('dev', isAndroid: isAndroid);

      expect(backend.options, dev);
      expect(backend.emulatorHost, isNull);
    });

    test('prod on $platform uses the prod project and no emulator', () {
      final backend = pick('prod', isAndroid: isAndroid);

      expect(backend.options, prod);
      expect(backend.emulatorHost, isNull);
    });
  }

  for (final env in ['', 'staging']) {
    test('ENV "$env" stops with the value and the missing argument', () {
      expect(
        () => pick(env, isAndroid: false),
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
    final config = jsonDecode(File('firebase.json').readAsStringSync()) as Map;
    final emulators = config['emulators'] as Map;

    expect((emulators['auth'] as Map)['port'], authEmulatorPort);
    expect((emulators['firestore'] as Map)['port'], firestoreEmulatorPort);
  });

  testWidgets('a widget reads a document from the overridden Firestore', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await _greetingDocument(firestore).set({'text': 'Hallo aus dem Fake'});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [firestoreProvider.overrideWithValue(firestore)],
        child: const _GreetingText(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hallo aus dem Fake'), findsOneWidget);
  });
}
