import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';

typedef Bun = ({String name, int rise});

/// 100 buns: `bun 0` (rise 0) to `bun 99` (rise 99).
final buns = <Bun>[for (var i = 0; i < 100; i++) (name: 'bun $i', rise: i)];

final columns = <KasuTableColumn<Bun>>[
  KasuTableColumn(
    id: 'name',
    header: const Text('Name'),
    cell: (context, b) => Text(b.name),
  ),
  KasuTableColumn(
    id: 'rise',
    header: const Text('Rise'),
    width: 120,
    sortKey: (b) => b.rise,
    cell: (context, b) => Text('${b.rise}'),
  ),
];

/// A 900×600 page; the header is 48 px and the rows 56 px, so the rows'
/// view is 552 px tall (496 with a pager under it).
Future<void> pump(WidgetTester tester, Widget body) async {
  tester.view.physicalSize = const Size(900, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pumpAndSettle();
}

/// How far the table's rows (or, [outer], the page) have scrolled.
double offset(WidgetTester tester, {bool outer = false}) => tester
    .state<ScrollableState>(
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .at(outer ? 0 : 1),
    )
    .position
    .pixels;

double rowsOffset(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .position
    .pixels;

Future<void> show(
  WidgetTester tester,
  KasuTableController c,
  int row, {
  double? alignment,
}) async {
  final done = c.showRow(row, alignment: alignment);
  await tester.pumpAndSettle();
  await done;
}

void main() {
  testWidgets('a row below the view: just enough to show its bottom', (
    tester,
  ) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    expect(c.hasTable, isTrue);
    await show(tester, c, 20);
    expect(rowsOffset(tester), 21 * 56 - 552);
    expect(find.text('bun 20').hitTestable(), findsOneWidget);
  });

  testWidgets('a row above the view: its top at the top', (tester) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    await show(tester, c, 50, alignment: 0);
    expect(rowsOffset(tester), 50 * 56);
    await show(tester, c, 10);
    expect(rowsOffset(tester), 10 * 56);
  });

  testWidgets('a row in view: no scroll', (tester) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    await show(tester, c, 3);
    expect(rowsOffset(tester), 0);
    // Its bottom just in view (row 8 ends at 504 of 552).
    await show(tester, c, 8);
    expect(rowsOffset(tester), 0);
  });

  testWidgets('aligned: placed there, and kept within the ends', (
    tester,
  ) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    await show(tester, c, 40, alignment: 0.5);
    expect(rowsOffset(tester), 40 * 56 - 0.5 * (552 - 56));
    // Never past the end, not even for a frame (no bounce back).
    final done = c.showRow(99, alignment: 0);
    expect(rowsOffset(tester), 100 * 56 - 552);
    await tester.pumpAndSettle();
    await done;
    expect(rowsOffset(tester), 100 * 56 - 552);
    await show(tester, c, 1, alignment: 1);
    expect(rowsOffset(tester), 0);
  });

  testWidgets('sorted: the row where the sort put it', (tester) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        controller: c,
        initialSort: const KasuTableSort('rise', ascending: false),
      ),
    );
    // bun 5 is 95th from the top (place 94).
    await show(tester, c, 5);
    expect(rowsOffset(tester), 95 * 56 - 552);
    expect(find.text('bun 5').hitTestable(), findsOneWidget);
  });

  testWidgets('paged: the row\'s page first, told', (tester) async {
    final c = KasuTableController();
    final pages = <int>[];
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        controller: c,
        paging: KasuLocalPaging(pageSize: 25, onPageChanged: pages.add),
      ),
    );
    await show(tester, c, 60);
    expect(pages, [2]);
    // Place 10 on page 3, under 496 px of rows.
    expect(rowsOffset(tester), 11 * 56 - 496);
    expect(find.text('bun 60').hitTestable(), findsOneWidget);
    // On the page already: no page change.
    await show(tester, c, 52);
    expect(pages, [2]);
  });

  testWidgets('paged: from a short page to a full one, the new page\'s '
      'length counts', (tester) async {
    final c = KasuTableController();
    // Pages of 30: the fourth holds 10 rows, which never scroll.
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        controller: c,
        paging: const KasuLocalPaging(pageSize: 30, initialPage: 3),
      ),
    );
    await show(tester, c, 25);
    expect(rowsOffset(tester), 26 * 56 - 496);
  });

  testWidgets('with a duration, it animates there', (tester) async {
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    final done = c.showRow(
      30,
      alignment: 0,
      duration: const Duration(milliseconds: 300),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final midway = rowsOffset(tester);
    expect(midway, greaterThan(0));
    expect(midway, lessThan(30 * 56));
    await tester.pumpAndSettle();
    await done;
    expect(rowsOffset(tester), 30 * 56);
  });

  testWidgets('out of range, or with no table: nothing', (tester) async {
    await KasuTableController().showRow(3);
    final c = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: c),
    );
    await show(tester, c, -1);
    await show(tester, c, 100);
    expect(rowsOffset(tester), 0);
  });

  testWidgets('shrink-wrapped in a page: the page scrolls, just enough', (
    tester,
  ) async {
    final c = KasuTableController();
    await pump(
      tester,
      SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 400),
            KasuTable<Bun>(
              rows: buns.take(30).toList(),
              columns: columns,
              controller: c,
              shrinkWrap: true,
            ),
          ],
        ),
      ),
    );
    await show(tester, c, 25);
    // Row 25 ends at 400 + 48 + 26 × 56 = 1904; the page is 600 tall.
    expect(offset(tester, outer: true), 1904 - 600);
    final row = tester.getRect(find.text('bun 25'));
    expect(row.bottom, lessThanOrEqualTo(600));
    // Above now: its top at the top.
    await show(tester, c, 2);
    expect(offset(tester, outer: true), 400 + 48 + 2 * 56);
    await show(tester, c, 15, alignment: 0.5);
    expect(
      offset(tester, outer: true),
      closeTo(400 + 48 + 15 * 56 - 0.5 * (600 - 56), 0.5),
    );
    // Near the end it can only go as far as the page does (2128 - 600).
    await show(tester, c, 25, alignment: 0.5);
    expect(offset(tester, outer: true), 400 + 48 + 30 * 56 - 600);
  });

  testWidgets('a controller follows the table it is given to', (tester) async {
    final a = KasuTableController();
    final b = KasuTableController();
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: a),
    );
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, controller: b),
    );
    expect(a.hasTable, isFalse);
    expect(b.hasTable, isTrue);
    await show(tester, b, 50, alignment: 0);
    expect(rowsOffset(tester), 50 * 56);
    await tester.pumpWidget(const SizedBox());
    expect(b.hasTable, isFalse);
  });
}
