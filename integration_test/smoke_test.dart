import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/backend.dart';
import 'package:herculade/main.dart' as app;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'a locally started app uses the Firebase emulators instead of a real project',
    (tester) async {
      _givenTheLocalConfiguration();

      await _whenTheAppStarts(tester);
      _thenItShowsTheStartScreen();

      final newUser = await _whenANewUserRegisters();
      await _thenTheAccountComesFromTheAuthEmulator(newUser);

      final forbiddenRead = _whenForbiddenDataIsRead();
      await _thenTheFirestoreEmulatorDeniesAccess(forbiddenRead);
    },
  );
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

Future<User> _whenANewUserRegisters() async {
  final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
    email: 'smoke@example.com',
    password: 'secret123', // gitleaks:allow
  );
  return credential.user!;
}

Future<void> _thenTheAccountComesFromTheAuthEmulator(User newUser) async {
  expect(
    await newUser.getIdToken(),
    endsWith('.'),
    reason: 'only the Auth emulator issues tokens without a signature',
  );
}

Future<void> _whenForbiddenDataIsRead() =>
    FirebaseFirestore.instance.doc('denied/any-path').get();

Future<void> _thenTheFirestoreEmulatorDeniesAccess(
  Future<void> forbiddenRead,
) async {
  // The real Firestore also denies the read, so the host must be the emulator. The web plugin does not expose the host.
  if (!kIsWeb) {
    expect(
      FirebaseFirestore.instance.settings.host,
      '$emulatorHostOnAndroid:$firestoreEmulatorPort',
    );
  }

  // Without a connection, the code would be "unavailable".
  await expectLater(
    forbiddenRead,
    throwsA(
      isA<FirebaseException>().having(
        (e) => e.code,
        'code',
        'permission-denied',
      ),
    ),
  );
}
