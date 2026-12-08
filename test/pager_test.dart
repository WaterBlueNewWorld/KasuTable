import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';

Future<void> pumpPager(
  WidgetTester tester,
  KasuPager pager, {
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(height: 56, child: pager),
        ),
      ),
    ),
  );
}

IconButton button(WidgetTester tester, String tooltip) => tester.widget(
  find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)),
);

void main() {
  group('pagerSlots', () {
    test('few pages: all of them', () {
      expect(pagerSlots(0, 1), [0]);
      expect(pagerSlots(3, 7), [0, 1, 2, 3, 4, 5, 6]);
    });

    test('near the start, the middle and the end: always 7, gaps as null', () {
      expect(pagerSlots(0, 10), [0, 1, 2, 3, 4, null, 9]);
      expect(pagerSlots(3, 10), [0, 1, 2, 3, 4, null, 9]);
      expect(pagerSlots(4, 10), [0, null, 3, 4, 5, null, 9]);
      expect(pagerSlots(5, 10), [0, null, 4, 5, 6, null, 9]);
      expect(pagerSlots(6, 10), [0, null, 5, 6, 7, 8, 9]);
      expect(pagerSlots(9, 10), [0, null, 5, 6, 7, 8, 9]);
    });

    test('every page of a long list: current and neighbours shown, no gap '
        'hides a single page, first and last always there', () {
      for (final count in [8, 9, 12, 40]) {
        for (var page = 0; page < count; page++) {
          final slots = pagerSlots(page, count);
          expect(slots, hasLength(7), reason: '$page/$count');
          expect(slots.first, 0);
          expect(slots.last, count - 1);
          for (final p in [page - 1, page, page + 1]) {
            if (p >= 0 && p < count) expect(slots, contains(p));
          }
          for (var i = 0; i < slots.length; i++) {
            if (slots[i] == null) {
              expect(slots[i + 1]! - slots[i - 1]!, greaterThan(2));
            }
          }
        }
      }
    });

    test('a wider pager shows more', () {
      expect(pagerSlots(10, 20, maxSlots: 9), [
        0, null, 8, 9, 10, 11, 12, null, 19, //
      ]);
    });
  });

  group('KasuPager', () {
    testWidgets('wide: range, numbers, first/previous/next/last', (
      tester,
    ) async {
      final asked = <int>[];
      await pumpPager(
        tester,
        KasuPager(
          page: 1,
          pageSize: 25,
          totalCount: 120,
          onPageChanged: asked.add,
        ),
      );
      expect(find.text('26–50 of 120'), findsOneWidget);
      for (final n in ['1', '2', '3', '4', '5']) {
        expect(find.text(n), findsOneWidget);
      }
      await tester.tap(find.text('4'));
      await tester.tap(find.byTooltip('Next page'));
      await tester.tap(find.byTooltip('Previous page'));
      await tester.tap(find.byTooltip('First page'));
      await tester.tap(find.byTooltip('Last page'));
      expect(asked, [3, 2, 0, 0, 4]);
    });

    testWidgets('the current page is marked and can\'t be pressed', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final asked = <int>[];
      await pumpPager(
        tester,
        KasuPager(
          page: 2,
          pageSize: 10,
          totalCount: 50,
          onPageChanged: asked.add,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 3')),
        matchesSemantics(
          label: 'Page 3',
          isSelected: true,
          isButton: true,
          hasSelectedState: true,
        ),
      );
      await tester.tap(find.text('3'));
      expect(asked, isEmpty);
      handle.dispose();
    });

    testWidgets('first and last pages disable the way out', (tester) async {
      await pumpPager(
        tester,
        KasuPager(page: 0, pageSize: 10, totalCount: 30, onPageChanged: (_) {}),
      );
      expect(button(tester, 'First page').onPressed, isNull);
      expect(button(tester, 'Previous page').onPressed, isNull);
      expect(button(tester, 'Next page').onPressed, isNotNull);
      await pumpPager(
        tester,
        KasuPager(page: 2, pageSize: 10, totalCount: 30, onPageChanged: (_) {}),
      );
      expect(button(tester, 'Next page').onPressed, isNull);
      expect(button(tester, 'Last page').onPressed, isNull);
      expect(find.text('21–30 of 30'), findsOneWidget);
    });

    testWidgets('rows per page', (tester) async {
      final sizes = <int>[];
      await pumpPager(
        tester,
        KasuPager(
          page: 0,
          pageSize: 25,
          totalCount: 120,
          onPageChanged: (_) {},
          onPageSizeChanged: sizes.add,
        ),
      );
      expect(find.text('Rows per page'), findsOneWidget);
      await tester.tap(find.text('25'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('50').last);
      await tester.pumpAndSettle();
      expect(sizes, [50]);
    });

    testWidgets('a bit narrower: the picker stays, the first/last arrows go '
        '(the numbers reach both ends)', (tester) async {
      await pumpPager(
        tester,
        KasuPager(
          page: 0,
          pageSize: 25,
          totalCount: 120,
          onPageChanged: (_) {},
          onPageSizeChanged: (_) {},
        ),
        // Test font: everything needs ~874 px, this layout ~778.
        width: 800,
      );
      expect(find.text('Rows per page'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.byTooltip('First page'), findsNothing);
      expect(find.byTooltip('Last page'), findsNothing);
      expect(find.byTooltip('Next page'), findsOneWidget);
    });

    testWidgets('narrower: "Page 3 of 10"; narrowest: "3 / 10" and arrows; '
        'never overflows', (tester) async {
      final pager = KasuPager(
        page: 2,
        pageSize: 10,
        totalCount: 100,
        onPageChanged: (_) {},
        onPageSizeChanged: (_) {},
      );
      // The test font is wide (every glyph 14 px), so the widths are too.
      await pumpPager(tester, pager, width: 600);
      expect(find.text('Page 3 of 10'), findsOneWidget);
      expect(find.text('21–30 of 100'), findsOneWidget);
      expect(find.text('Rows per page'), findsNothing);
      await pumpPager(tester, pager, width: 320);
      expect(find.text('3 / 10'), findsOneWidget);
      expect(find.byTooltip('First page'), findsNothing);
      expect(find.byTooltip('Next page'), findsOneWidget);
      // Too small even for that: it shrinks instead of overflowing.
      await pumpPager(tester, pager, width: 120);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Next page'), findsOneWidget);
    });

    testWidgets('unknown total: open range, Next from hasNextPage, no Last', (
      tester,
    ) async {
      await pumpPager(
        tester,
        KasuPager(
          page: 1,
          pageSize: 50,
          totalCount: null,
          hasNextPage: true,
          pageItemCount: 50,
          onPageChanged: (_) {},
        ),
      );
      expect(find.text('51–100'), findsOneWidget);
      expect(find.text('Page 2'), findsOneWidget);
      expect(find.byTooltip('Last page'), findsNothing);
      expect(button(tester, 'Next page').onPressed, isNotNull);
      await pumpPager(
        tester,
        KasuPager(
          page: 1,
          pageSize: 50,
          totalCount: null,
          pageItemCount: 7,
          onPageChanged: (_) {},
        ),
      );
      expect(find.text('51–57'), findsOneWidget);
      expect(button(tester, 'Next page').onPressed, isNull);
    });

    testWidgets('an empty list: 0–0 of 0, nowhere to go', (tester) async {
      await pumpPager(
        tester,
        KasuPager(page: 0, pageSize: 25, totalCount: 0, onPageChanged: (_) {}),
      );
      expect(find.text('0–0 of 0'), findsOneWidget);
      expect(button(tester, 'Next page').onPressed, isNull);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('disabled while loading', (tester) async {
      await pumpPager(
        tester,
        KasuPager(
          page: 1,
          pageSize: 10,
          totalCount: 50,
          enabled: false,
          onPageChanged: (_) {},
        ),
      );
      expect(button(tester, 'Next page').onPressed, isNull);
      expect(button(tester, 'Previous page').onPressed, isNull);
    });

    testWidgets('labels can be replaced', (tester) async {
      await pumpPager(
        tester,
        KasuPager(
          page: 0,
          pageSize: 10,
          totalCount: 30,
          onPageChanged: (_) {},
          labels: KasuPagerLabels(
            range: (a, b, t) => '$a a $b de $t',
            nextPage: 'Siguiente',
          ),
        ),
      );
      expect(find.text('1 a 10 de 30'), findsOneWidget);
      expect(find.byTooltip('Siguiente'), findsOneWidget);
    });
  });
}
