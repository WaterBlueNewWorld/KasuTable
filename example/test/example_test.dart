import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table_example/main.dart';

void main() {
  testWidgets('every tab shows a table', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ExampleApp());
    expect(find.text('Title'), findsOneWidget);

    for (final tab in ['Local pages', 'Server pages', 'Load more']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      // Let the fake server or the load-more batch answer.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Title'), findsOneWidget, reason: tab);
    }
  });
}
