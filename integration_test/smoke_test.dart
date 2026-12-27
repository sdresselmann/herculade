import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/backend.dart';
import 'package:herculade/main.dart' as app;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a locally started app works with the local Firebase emulators', (
    tester,
  ) async {
    _givenTheLocalConfiguration();

    await _whenTheAppStarts(tester);

    _thenItShowsTheStartScreen();
    await _thenANewUserCanRegisterInTheAuthEmulator();
    await _thenTheFirestoreEmulatorBlocksForbiddenData();
  });
}

void _givenTheLocalConfiguration() {
  expect(
    const String.fromEnvironment('ENV'),
    'local',
    reason: 'any other ENV would create the test account in a real project',
  );
}

Future<void> _whenTheAppStarts(WidgetTester tester) async {
  await app.main();
  await tester.pumpAndSettle();
}

void _thenItShowsTheStartScreen() {
  expect(find.byType(app.StartScreen), findsOneWidget);
}

Future<void> _thenANewUserCanRegisterInTheAuthEmulator() async {
  const email = 'smoke@example.com';

  final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
    email: email,
    password: 'secret123', // gitleaks:allow
  );

  expect(credential.user!.email, email);
}

// firestore.rules forbid every path outside users/. Without a connection, the error would be "unavailable".
Future<void> _thenTheFirestoreEmulatorBlocksForbiddenData() async {
  // The real Firestore also denies the read, so the host must be the emulator. The web plugin does not expose the host.
  if (!kIsWeb) {
    expect(
      FirebaseFirestore.instance.settings.host,
      '$emulatorHostOnAndroid:$firestoreEmulatorPort',
    );
  }

  await expectLater(
    FirebaseFirestore.instance.doc('denied/any-path').get(),
    throwsA(
      isA<FirebaseException>().having(
        (e) => e.code,
        'code',
        'permission-denied',
      ),
    ),
  );
}
