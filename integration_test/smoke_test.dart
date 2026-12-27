import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/backend.dart';
import 'package:herculade/main.dart' as app;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app starts, and both emulators answer', (tester) async {
    expect(
      const String.fromEnvironment('ENV'),
      'local',
      reason: 'any other ENV would create the test account in a real project',
    );

    await app.main();
    await tester.pumpAndSettle();
    expect(find.byType(app.StartScreen), findsOneWidget);

    await _expectAuthCreatesAccount();
    await _expectFirestoreDeniesRead();
  });
}

Future<void> _expectAuthCreatesAccount() async {
  const email = 'smoke@example.com';

  final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
    email: email,
    password: 'secret123', // gitleaks:allow
  );

  expect(credential.user!.email, email);
}

// The rules deny every path outside users/. The denial is the server's answer, so it proves the connection.
Future<void> _expectFirestoreDeniesRead() async {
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
