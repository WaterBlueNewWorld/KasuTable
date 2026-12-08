import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';

typedef Bun = ({String name, int? rise});

const buns = <Bun>[
  (name: 'melon pan', rise: 30),
  (name: 'koppepan', rise: null),
  (name: 'anpan', rise: 10),
  (name: 'curry pan', rise: 10),
];

final columns = <KasuTableColumn<Bun>>[
  KasuTableColumn(
    id: 'name',
    header: const Text('Name'),
    sortKey: (b) => b.name,
    cell: (context, b) => Text(b.name, key: ValueKey('bun-${b.name}')),
  ),
  KasuTableColumn(
    id: 'rise',
    header: const Text('Rise'),
    width: 120,
    sortKey: (b) => b.rise,
    cell: (context, b) => Text('${b.rise ?? '—'}'),
  ),
  KasuTableColumn(
    id: 'note',
    header: const Text('Note'),
    width: 120,
    cell: (context, b) => const Text('tasty'),
  ),
];

Future<void> pump(
  WidgetTester tester,
  Widget table, {
  Size size = const Size(900, 600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: table)));
  await tester.pumpAndSettle();
}

/// The bun names on screen, top to bottom.
List<String> order(WidgetTester tester) {
  final found = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('bun-'),
  );
  final items = [
    for (final e in found.evaluate())
      (
        (e.widget.key! as ValueKey<String>).value.substring(4),
        tester.getTopLeft(find.byWidget(e.widget)).dy,
      ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final i in items) i.$1];
}

void main() {
  group('columnWidths', () {
    KasuTableColumn<Bun> col({double? width, int flex = 1, double min = 100}) =>
        KasuTableColumn(
          id: '$width$flex$min',
          header: const SizedBox(),
          width: width,
          flex: flex,
          minWidth: min,
          cell: (context, b) => const SizedBox(),
        );

    test('fixed columns keep their width; the rest split by flex', () {
      expect(columnWidths([col(flex: 3), col(flex: 1), col(width: 100)], 900), [
        600,
        200,
        100,
      ]);
    });

    test('rounding leftovers go to the first flexible column', () {
      final widths = columnWidths([col(), col(), col()], 1000);
      expect(widths, [334, 333, 333]);
      expect(widths.reduce((a, b) => a + b), 1000);
    });

    test('never under the minimum (the table then scrolls)', () {
      expect(
        columnWidths([col(min: 200), col(min: 50), col(width: 300)], 500),
        [200, 100, 300],
      );
    });

    test('an unbounded width gives flexible columns their minimum', () {
      expect(columnWidths([col(min: 150), col(width: 80)], double.infinity), [
        150,
        80,
      ]);
    });
  });

  group('sortedIndexes', () {
    test('stable, nulls last both ways', () {
      expect(sortedIndexes(buns, columns, const KasuTableSort('rise')), [
        2, 3, 0, 1, //
      ]);
      expect(
        sortedIndexes(
          buns,
          columns,
          const KasuTableSort('rise', ascending: false),
        ),
        [0, 2, 3, 1],
      );
    });

    test('no sort, or an unsortable column: the rows\' own order', () {
      expect(sortedIndexes(buns, columns, null), [0, 1, 2, 3]);
      expect(sortedIndexes(buns, columns, const KasuTableSort('note')), [
        0, 1, 2, 3, //
      ]);
    });

    test('next: up, down, none', () {
      const up = KasuTableSort('x');
      expect(up.next, const KasuTableSort('x', ascending: false));
      expect(up.next!.next, isNull);
    });
  });

  testWidgets('shows the headers and rows in the given order', (tester) async {
    await pump(tester, KasuTable<Bun>(rows: buns, columns: columns));
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Rise'), findsOneWidget);
    expect(order(tester), ['melon pan', 'koppepan', 'anpan', 'curry pan']);
  });

  testWidgets('a header sorts up, then down, then back; an arrow shows the '
      'direction', (tester) async {
    KasuTableSort? reported = const KasuTableSort('unset');
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        onSortChanged: (s) => reported = s,
      ),
    );
    await tester.tap(find.text('Rise'));
    await tester.pumpAndSettle();
    expect(order(tester), ['anpan', 'curry pan', 'melon pan', 'koppepan']);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    expect(reported, const KasuTableSort('rise'));

    await tester.tap(find.text('Rise'));
    await tester.pumpAndSettle();
    expect(order(tester), ['melon pan', 'anpan', 'curry pan', 'koppepan']);
    expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);

    await tester.tap(find.text('Rise'));
    await tester.pumpAndSettle();
    expect(order(tester), ['melon pan', 'koppepan', 'anpan', 'curry pan']);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
    expect(find.byIcon(Icons.arrow_downward_rounded), findsNothing);
    expect(reported, isNull);
  });

  testWidgets('a column without sortKey does not sort', (tester) async {
    await pump(tester, KasuTable<Bun>(rows: buns, columns: columns));
    await tester.tap(find.text('Note'));
    await tester.pumpAndSettle();
    expect(order(tester), ['melon pan', 'koppepan', 'anpan', 'curry pan']);
  });

  testWidgets('new rows keep the current sort; initialSort applies', (
    tester,
  ) async {
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns.take(2).toList(),
        columns: columns,
        initialSort: const KasuTableSort('name'),
      ),
    );
    expect(order(tester), ['koppepan', 'melon pan']);
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        initialSort: const KasuTableSort('name'),
      ),
    );
    expect(order(tester), ['anpan', 'curry pan', 'koppepan', 'melon pan']);
  });

  testWidgets('only the visible rows are built', (tester) async {
    final many = [for (var i = 0; i < 1000; i++) (name: 'bun $i', rise: i)];
    await pump(tester, KasuTable<Bun>(rows: many, columns: columns));
    final built = order(tester).length;
    expect(built, greaterThan(5));
    expect(built, lessThan(40));
    await tester.drag(find.text('bun 3'), const Offset(0, -60000));
    await tester.pumpAndSettle();
    expect(find.text('bun 999'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget, reason: 'the header stays');
  });

  testWidgets('the footer sits after the last row', (tester) async {
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        footer: const Text('That’s every bun.'),
      ),
    );
    expect(
      tester.getTopLeft(find.text('That’s every bun.')).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const ValueKey('bun-curry pan'))).dy,
      ),
    );
  });

  testWidgets('load more: runs once when the end shows, not again while '
      'loading; gone without hasMore', (tester) async {
    var calls = 0;
    final pending = Completer<void>();
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        hasMore: true,
        onLoadMore: () {
          calls++;
          return pending.future;
        },
        loadMoreBuilder: (_) => const Text('Baking more…'),
      ),
    );
    expect(find.text('Baking more…'), findsOneWidget);
    expect(calls, 1);
    await tester.drag(find.text('anpan'), const Offset(0, -50));
    await tester.pump();
    expect(calls, 1);
    pending.complete();
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        onLoadMore: () async => calls++,
      ),
    );
    expect(find.text('Baking more…'), findsNothing);
    expect(calls, 1);
  });

  testWidgets('shrinkWrap is as tall as its rows', (tester) async {
    await pump(
      tester,
      ListView(
        children: [
          KasuTable<Bun>(
            rows: buns,
            columns: columns,
            shrinkWrap: true,
            rowHeight: 50,
            headerHeight: 40,
          ),
          const Text('After the table'),
        ],
      ),
    );
    expect(tester.getSize(find.byType(KasuTable<Bun>)).height, 40 + 4 * 50);
    expect(tester.getTopLeft(find.text('After the table')).dy, 240);
  });

  testWidgets('columns wider than the space scroll sideways, with the header', (
    tester,
  ) async {
    final wide = [
      for (final c in columns)
        KasuTableColumn<Bun>(
          id: c.id,
          header: c.header,
          cell: c.cell,
          width: 300,
          sortKey: c.sortKey,
        ),
    ];
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: wide),
      size: const Size(400, 600),
    );
    expect(find.text('Note'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Note')).dx, greaterThan(400));
    await tester.drag(find.text('Name'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Note')).dx, lessThan(400));
  });

  testWidgets('a row lights up under the mouse', (tester) async {
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        style: const KasuTableStyle(hoverColor: Color(0xFFABCDEF)),
      ),
    );
    Color? colorOf(String name) {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.byKey(ValueKey('bun-$name')),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color;
    }

    expect(colorOf('anpan'), isNull);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.text('anpan')));
    await tester.pump();
    expect(colorOf('anpan'), const Color(0xFFABCDEF));
    expect(colorOf('melon pan'), isNull);
  });

  group('row events (context menus)', () {
    testWidgets('right-click reports the item, column and position', (
      tester,
    ) async {
      final events = <KasuRowEvent<Bun>>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: buns,
          columns: columns,
          initialSort: const KasuTableSort('name'),
          onRowSecondaryTap: events.add,
        ),
      );
      final at = tester.getCenter(find.text('curry pan'));
      await tester.tapAt(
        at,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      final e = events.single;
      expect(e.item.name, 'curry pan');
      expect(e.rowIndex, 3, reason: 'its index in rows');
      expect(e.displayIndex, 1, reason: 'second on screen (sorted by name)');
      expect(e.columnId, 'name');
      expect(e.globalPosition, at);
      expect(e.kind, PointerDeviceKind.mouse);

      await tester.tapAt(
        tester.getCenter(find.text('tasty').first),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(events.last.columnId, 'note');
    });

    testWidgets('long-press reports the item', (tester) async {
      final events = <KasuRowEvent<Bun>>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: buns,
          columns: columns,
          onRowLongPress: events.add,
        ),
      );
      await tester.longPress(find.text('koppepan'));
      await tester.pump();
      expect(events.single.item.name, 'koppepan');
      expect(events.single.columnId, 'name');
    });

    testWidgets('tap reports the item; a cell\'s own button still works', (
      tester,
    ) async {
      final rowTaps = <String>[];
      var buttonTaps = 0;
      await pump(
        tester,
        KasuTable<Bun>(
          rows: buns,
          columns: [
            ...columns,
            KasuTableColumn<Bun>(
              id: 'act',
              header: const Text('Act'),
              width: 80,
              cell: (context, b) => IconButton(
                tooltip: 'Edit ${b.name}',
                icon: const Icon(Icons.edit),
                onPressed: () => buttonTaps++,
              ),
            ),
          ],
          onRowTap: (e) => rowTaps.add(e.item.name),
        ),
        size: const Size(1000, 600),
      );
      await tester.tap(find.text('anpan'));
      await tester.tap(find.byTooltip('Edit melon pan'));
      await tester.pump();
      expect(rowTaps, ['anpan']);
      expect(buttonTaps, 1);
    });
  });
}
