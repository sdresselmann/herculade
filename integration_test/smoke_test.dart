import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/backend.dart';
import 'package:herculade/main.dart' as app;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app starts and reaches the Auth and Firestore emulators', (
    tester,
  ) async {
    expect(
      const String.fromEnvironment('ENV'),
      'local',
      reason: 'any other ENV would create the test account in a real project',
    );

    await app.main();
    await tester.pumpAndSettle();
    expect(find.text('Herculade'), findsOneWidget);

    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(
          email: 'smoke@example.com',
          password: 'secret123', // gitleaks:allow
        );
    expect(credential.user!.email, 'smoke@example.com');

    // The real Firestore also answers permission-denied for the demo project. The web plugin does not expose the host.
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
  });
}
