import 'package:flutter_test/flutter_test.dart';
import 'package:herculade/main.dart';

void main() {
  testWidgets('start screen shows the app title from the ARB file', (
    tester,
  ) async {
    await tester.pumpWidget(const HerculadeApp());
    await tester.pumpAndSettle();

    expect(find.text('Herculade'), findsOneWidget);
  });
}
