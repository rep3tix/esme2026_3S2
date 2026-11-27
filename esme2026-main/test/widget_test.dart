import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esme26/main.dart';

Future<void> tapEnroll(WidgetTester tester) async {
  final button = find.text('Enroll');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('Invalid birth date shows an error instead of enrolling', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.enterText(find.widgetWithText(TextField, 'Birth Date'), '12/05/2001');
    await tapEnroll(tester);

    expect(find.text('Birth date must be in YYYY-MM-DD format'), findsOneWidget);
    expect(find.textContaining('User enrolled'), findsNothing);
  });

  testWidgets('Valid form enrolls the user', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.enterText(find.widgetWithText(TextField, 'First Name'), 'Ada');
    await tester.enterText(find.widgetWithText(TextField, 'Last Name'), 'Lovelace');
    await tester.enterText(find.widgetWithText(TextField, 'Birth Date'), '2001-05-12');
    await tapEnroll(tester);

    expect(find.text('User enrolled: Ada Lovelace'), findsOneWidget);
  });
}
