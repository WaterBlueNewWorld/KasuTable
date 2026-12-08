import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';

typedef Bun = ({String name, int rise});

const buns = <Bun>[(name: 'melon pan', rise: 30), (name: 'anpan', rise: 10)];

/// Name (flexible), Rise (150 wide, resizable from 80 to 400, sortable) and
/// Note (120 wide, fixed).
List<KasuTableColumn<Bun>> columns({
  bool resizable = true,
  double nameMin = 100,
}) => [
  KasuTableColumn(
    id: 'name',
    header: const Text('Name'),
    minWidth: nameMin,
    cell: (context, b) => Text(b.name, key: ValueKey('bun-${b.name}')),
  ),
  KasuTableColumn(
    id: 'rise',
    header: const Text('Rise'),
    width: 150,
    minWidth: 80,
    maxWidth: 400,
    resizable: resizable,
    sortKey: (b) => b.rise,
    cell: (context, b) => Text('${b.rise}'),
  ),
  KasuTableColumn(
    id: 'note',
    header: const Text('Note'),
    width: 120,
    cell: (context, b) => const Text('tasty'),
  ),
];

final resized = <(String, double?)>[];

Future<void> pump(
  WidgetTester tester, {
  List<KasuTableColumn<Bun>>? cols,
  Map<String, double> initial = const {},
  TextDirection direction = TextDirection.ltr,
  String Function(String id)? label,
}) async {
  resized.clear();
  tester.view.physicalSize = const Size(900, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final table = KasuTable<Bun>(
    rows: buns,
    columns: cols ?? columns(),
    initialColumnWidths: initial,
    onColumnResized: (id, w) => resized.add((id, w)),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: label == null
              ? table
              : KasuTable<Bun>(
                  rows: buns,
                  columns: cols ?? columns(),
                  resizeLabel: label,
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The width of the column whose header says [header].
double widthOf(WidgetTester tester, String header) => tester
    .getSize(
      find
          .ancestor(of: find.text(header), matching: find.byType(SizedBox))
          .first,
    )
    .width;

final handle = find.byKey(const ValueKey('kasu-resize-rise'));

void main() {
  group('columnWidths with overrides', () {
    KasuTableColumn<Bun> col(
      String id, {
      double? width,
      double min = 100,
      double max = double.infinity,
    }) => KasuTableColumn(
      id: id,
      header: Text(id),
      width: width,
      minWidth: min,
      maxWidth: max,
      cell: (context, b) => const SizedBox(),
    );

    test('a resized column is fixed; the flexible ones share the rest', () {
      expect(columnWidths([col('a'), col('b')], 1000, overrides: {'a': 300}), [
        300,
        700,
      ]);
      expect(
        columnWidths(
          [col('a', width: 200), col('b')],
          1000,
          overrides: {'a': 350},
        ),
        [350, 650],
      );
      // Only the columns still flexible share it, by flex, and the
      // rounding leftover goes to the first of them, not to a resized one.
      expect(
        columnWidths(
          [col('a'), col('b'), col('c')],
          1001,
          overrides: {'a': 300},
        ),
        [300, 351, 350],
      );
    });

    test('kept between the column\'s least and most', () {
      expect(
        columnWidths(
          [col('a', min: 120, max: 400), col('b')],
          1000,
          overrides: {'a': 50},
        ),
        [120, 880],
      );
      expect(
        columnWidths(
          [col('a', min: 120, max: 400), col('b')],
          1000,
          overrides: {'a': 900},
        ),
        [400, 600],
      );
    });

    test('an unknown id changes nothing', () {
      expect(columnWidths([col('a'), col('b')], 1000, overrides: {'zz': 300}), [
        500,
        500,
      ]);
    });
  });

  testWidgets('only a resizable column has a handle', (tester) async {
    await pump(tester, cols: columns(resizable: false));
    expect(handle, findsNothing);
    await pump(tester);
    expect(handle, findsOneWidget);
    expect(find.byKey(const ValueKey('kasu-resize-name')), findsNothing);
    expect(find.byKey(const ValueKey('kasu-resize-note')), findsNothing);
  });

  testWidgets('dragging the handle resizes the column, the flexible one gives '
      'way, and the width is told when let go', (tester) async {
    await pump(tester);
    expect(widthOf(tester, 'Rise'), 150);
    expect(widthOf(tester, 'Name'), 630);
    await tester.drag(handle, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 210);
    expect(widthOf(tester, 'Name'), 570);
    expect(widthOf(tester, 'Note'), 120);
    expect(resized, [('rise', 210.0)]);
  });

  testWidgets('the column follows the drag before it is let go; only the '
      'end is told', (tester) async {
    await pump(tester);
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(30, 0));
    await tester.pump();
    await drag.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(widthOf(tester, 'Rise'), 200);
    expect(resized, isEmpty);
    await drag.up();
    await tester.pumpAndSettle();
    expect(resized, [('rise', 200.0)]);
  });

  testWidgets('a drag or a click on the handle does not sort; the header '
      'still does', (tester) async {
    await pump(tester);
    List<String> order() => [
      for (final b in buns) (b.name, tester.getTopLeft(find.text(b.name)).dy),
    ].sorted();
    final before = order();
    await tester.drag(handle, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(order(), before);
    // Beside the drawn rule, still on the handle.
    await tester.tapAt(tester.getTopLeft(handle) + const Offset(1, 10));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(order(), before);
    await tester.tap(find.text('Rise'));
    await tester.pumpAndSettle();
    expect(order(), isNot(before));
  });

  testWidgets('kept between the least and the most', (tester) async {
    await pump(tester);
    await tester.drag(handle, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 80);
    await tester.drag(handle, const Offset(1000, 0));
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 400);
    expect(resized, [('rise', 80.0), ('rise', 400.0)]);
  });

  testWidgets('a double tap gives the column its own width back', (
    tester,
  ) async {
    await pump(tester);
    await tester.drag(handle, const Offset(60, 0));
    await tester.pumpAndSettle();
    await tester.tap(handle);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 150);
    expect(widthOf(tester, 'Name'), 630);
    expect(resized, [('rise', 210.0), ('rise', null)]);
  });

  testWidgets('widths kept before are where it starts, within the limits', (
    tester,
  ) async {
    await pump(tester, initial: {'rise': 250});
    expect(widthOf(tester, 'Rise'), 250);
    expect(widthOf(tester, 'Name'), 530);
    // Read when the table is first built: a new table.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, initial: {'rise': 999});
    expect(widthOf(tester, 'Rise'), 400);
    expect(resized, isEmpty);
  });

  testWidgets('focused, ← and → move it by 16 px', (tester) async {
    await pump(tester);
    Focus.of(
      tester.element(
        find.descendant(of: handle, matching: find.byType(MouseRegion)).first,
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 166);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 134);
    expect(resized, [('rise', 166.0), ('rise', 150.0), ('rise', 134.0)]);
  });

  testWidgets('right to left, the end edge is on the left', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    expect(
      tester.getCenter(handle).dx,
      lessThan(tester.getCenter(find.text('Rise')).dx),
    );
    await tester.drag(handle, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 210);
    Focus.of(
      tester.element(
        find.descendant(of: handle, matching: find.byType(MouseRegion)).first,
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Rise'), 226);
  });

  testWidgets('past the flexible column\'s least, the table scrolls sideways', (
    tester,
  ) async {
    await pump(tester, cols: columns(nameMin: 600));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      ),
      findsNothing,
    );
    await tester.drag(handle, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(widthOf(tester, 'Name'), 600);
    expect(widthOf(tester, 'Rise'), 210);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      ),
      findsOneWidget,
    );
  });

  testWidgets('screen readers hear a named slider with its width', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(
      tester.getSemantics(handle),
      isSemantics(
        label: 'Resize column rise',
        value: '150',
        increasedValue: '166',
        decreasedValue: '134',
      ),
    );
    await pump(tester, label: (id) => 'Cambiar tamaño: $id');
    expect(
      tester.getSemantics(handle),
      isSemantics(label: 'Cambiar tamaño: rise'),
    );
    semantics.dispose();
  });
}

extension on List<(String, double)> {
  List<String> sorted() => ([
    ...this,
  ]..sort((a, b) => a.$2.compareTo(b.$2))).map((e) => e.$1).toList();
}
