import 'package:flutter_test/flutter_test.dart';

import 'package:note_app/main.dart';

void main() {
  testWidgets('Notes page loads correctly', (WidgetTester tester) async {
    // Build the app.
    await tester.pumpWidget(const NotesApp());

    // Check that app screen opened.
    expect(find.text('My Notes'), findsOneWidget);
  });
}
