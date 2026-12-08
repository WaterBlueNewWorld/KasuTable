import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';

import 'kasu_table_test.dart' show Bun, buns, columns, order, pump;

/// [finder] inside the pager (cells may show the same numbers).
Finder inPager(Finder finder) =>
    find.descendant(of: find.byType(KasuPager), matching: finder);

/// Ten buns: "bun 0" … "bun 9", rising 9 … 0 minutes.
final tenBuns = [for (var i = 0; i < 10; i++) (name: 'bun $i', rise: 9 - i)];

final tenColumns = <KasuTableColumn<Bun>>[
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
    cell: (context, b) => Text('${b.rise}'),
  ),
];

void main() {
  group('local paging (all rows loaded)', () {
    testWidgets('shows one page at a time with a pager under it', (
      tester,
    ) async {
      final pages = <int>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: tenColumns,
          paging: KasuLocalPaging(pageSize: 4, onPageChanged: pages.add),
        ),
      );
      expect(order(tester), ['bun 0', 'bun 1', 'bun 2', 'bun 3']);
      expect(find.text('1–4 of 10'), findsOneWidget);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(order(tester), ['bun 4', 'bun 5', 'bun 6', 'bun 7']);
      await tester.tap(inPager(find.text('3')));
      await tester.pumpAndSettle();
      expect(order(tester), ['bun 8', 'bun 9']);
      expect(find.text('9–10 of 10'), findsOneWidget);
      expect(pages, [1, 2]);
    });

    testWidgets('sorting sorts every row, then goes back to page 1', (
      tester,
    ) async {
      final pages = <int>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: tenColumns,
          paging: KasuLocalPaging(
            pageSize: 4,
            initialPage: 2,
            onPageChanged: pages.add,
          ),
        ),
      );
      expect(order(tester), ['bun 8', 'bun 9']);
      await tester.tap(find.text('Rise'));
      await tester.pumpAndSettle();
      // Rise ascending: bun 9 (0 min) first, across all pages.
      expect(order(tester), ['bun 9', 'bun 8', 'bun 7', 'bun 6']);
      expect(find.text('1–4 of 10'), findsOneWidget);
      expect(pages, [0]);
    });

    testWidgets('a new page size keeps the first row in view', (tester) async {
      final sizes = <int>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: tenColumns,
          paging: KasuLocalPaging(
            pageSize: 2,
            initialPage: 3,
            pageSizeOptions: const [2, 5],
            onPageSizeChanged: sizes.add,
          ),
        ),
        size: const Size(1000, 700),
      );
      expect(order(tester), ['bun 6', 'bun 7']);
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5').last);
      await tester.pumpAndSettle();
      expect(sizes, [5]);
      // Row 7 (bun 6) is on page 2 of 5-row pages.
      expect(order(tester), ['bun 5', 'bun 6', 'bun 7', 'bun 8', 'bun 9']);
    });

    testWidgets('fewer rows: a page that no longer exists shows the last one', (
      tester,
    ) async {
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: tenColumns,
          paging: const KasuLocalPaging(pageSize: 4, initialPage: 2),
        ),
      );
      expect(order(tester), ['bun 8', 'bun 9']);
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns.take(5).toList(),
          columns: tenColumns,
          paging: const KasuLocalPaging(pageSize: 4, initialPage: 2),
        ),
      );
      expect(order(tester), ['bun 4']);
      expect(find.text('5–5 of 5'), findsOneWidget);
    });

    testWidgets('the footer only shows on the last page', (tester) async {
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: tenColumns,
          footer: const Text('That’s every bun.'),
          paging: const KasuLocalPaging(pageSize: 4),
        ),
      );
      expect(find.text('That’s every bun.'), findsNothing);
      await tester.tap(find.byTooltip('Last page'));
      await tester.pumpAndSettle();
      expect(find.text('That’s every bun.'), findsOneWidget);
    });

    testWidgets('shrinkWrap: header, the page\'s rows and the pager', (
      tester,
    ) async {
      await pump(
        tester,
        ListView(
          children: [
            KasuTable<Bun>(
              rows: tenBuns,
              columns: tenColumns,
              shrinkWrap: true,
              rowHeight: 50,
              headerHeight: 40,
              pagerHeight: 56,
              paging: const KasuLocalPaging(pageSize: 3),
            ),
          ],
        ),
      );
      expect(
        tester.getSize(find.byType(KasuTable<Bun>)).height,
        40 + 3 * 50 + 56,
      );
    });

    testWidgets('the pager stays put when the columns scroll sideways', (
      tester,
    ) async {
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns,
          columns: [
            for (final c in tenColumns)
              KasuTableColumn<Bun>(
                id: c.id,
                header: c.header,
                cell: c.cell,
                width: 400,
              ),
          ],
          paging: const KasuLocalPaging(pageSize: 4),
        ),
        size: const Size(500, 600),
      );
      final before = tester.getTopLeft(find.byTooltip('Next page'));
      await tester.drag(find.text('Name'), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Name')).dx, lessThan(0));
      expect(tester.getTopLeft(find.byTooltip('Next page')), before);
    });
  });

  group('remote paging (the owner fetches pages)', () {
    testWidgets('shows the rows given and asks for other pages', (
      tester,
    ) async {
      final asked = <int>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns.sublist(4, 8),
          columns: tenColumns,
          paging: KasuRemotePaging(
            page: 1,
            pageSize: 4,
            totalCount: 10,
            onPageChanged: asked.add,
          ),
        ),
      );
      expect(order(tester), ['bun 4', 'bun 5', 'bun 6', 'bun 7']);
      expect(find.text('5–8 of 10'), findsOneWidget);
      await tester.tap(find.byTooltip('Next page'));
      await tester.tap(inPager(find.text('1')));
      expect(asked, [2, 0]);
    });

    testWidgets('while loading: a progress bar, and the pager waits', (
      tester,
    ) async {
      // Not pump(): the progress bar never settles.
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KasuTable<Bun>(
              rows: tenBuns.sublist(0, 4),
              columns: tenColumns,
              paging: KasuRemotePaging(
                page: 0,
                pageSize: 4,
                totalCount: 10,
                loading: true,
                onPageChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      final next = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Next page'),
          matching: find.byType(IconButton),
        ),
      );
      expect(next.onPressed, isNull);
    });

    testWidgets('headers don\'t reorder a page; they report the sort', (
      tester,
    ) async {
      final sorts = <KasuTableSort?>[];
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns.sublist(0, 4),
          columns: tenColumns,
          onSortChanged: sorts.add,
          paging: KasuRemotePaging(
            page: 0,
            pageSize: 4,
            totalCount: 10,
            onPageChanged: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Rise'));
      await tester.pumpAndSettle();
      expect(order(tester), ['bun 0', 'bun 1', 'bun 2', 'bun 3']);
      expect(sorts, [const KasuTableSort('rise')]);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    });

    testWidgets('unknown total: Next follows hasNextPage', (tester) async {
      await pump(
        tester,
        KasuTable<Bun>(
          rows: tenBuns.sublist(0, 4),
          columns: tenColumns,
          footer: const Text('That’s every bun.'),
          paging: KasuRemotePaging(
            page: 0,
            pageSize: 4,
            totalCount: null,
            hasNextPage: true,
            onPageChanged: (_) {},
          ),
        ),
      );
      expect(find.text('1–4'), findsOneWidget);
      expect(find.text('That’s every bun.'), findsNothing);
    });
  });

  testWidgets('sortLocally false: a scrolling table only reports the sort', (
    tester,
  ) async {
    final sorts = <KasuTableSort?>[];
    await pump(
      tester,
      KasuTable<Bun>(
        rows: buns,
        columns: columns,
        sortLocally: false,
        onSortChanged: sorts.add,
      ),
    );
    await tester.tap(find.text('Rise'));
    await tester.pumpAndSettle();
    expect(order(tester), ['melon pan', 'koppepan', 'anpan', 'curry pan']);
    expect(sorts, [const KasuTableSort('rise')]);
  });

  testWidgets('no rows: the empty message under the header', (tester) async {
    await pump(
      tester,
      KasuTable<Bun>(
        rows: const [],
        columns: columns,
        empty: const Text('No buns yet.'),
        paging: const KasuLocalPaging(pageSize: 4),
      ),
    );
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('No buns yet.'), findsOneWidget);
    expect(find.text('0–0 of 0'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('No buns yet.')).dy,
      greaterThan(tester.getBottomLeft(find.text('Name')).dy),
    );
  });
}
