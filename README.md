# kasu_table

A data table for Flutter, as a small package that depends only on Flutter and its Material
library ([material_ui](https://pub.dev/packages/material_ui)); it needs Flutter 3.47 or later.
It draws the header and the rows and nothing around them (no card, no border), so an app can
wrap it in its own look.

## What it does

- **Columns:** a fixed `width`, or a `flex` share of the width left with a `minWidth`. If the
  minimums don't fit, the header and rows scroll sideways together.
- **Resizing columns (opt in):** a column with `resizable: true` has a handle on the end edge
  of its header (see [Resizing columns](#resizing-columns)).
- **Scrolling to a row:** a `KasuTableController` brings a row into view from outside the table
  (see [Scrolling to a row](#scrolling-to-a-row)).
- **Sorting:** tapping a sortable header (one with a `sortKey`) sorts up, again down, a third
  time back to the rows' own order. Nulls go last both ways; equal values keep their order. An
  arrow shows the direction. `initialSort` and `onSortChanged` let a page start sorted or
  remember the order. With `sortLocally: false` the table only shows the arrow and reports the
  sort, for a server to sort. The sorting algorithm is pluggable (see
  [Sorting algorithms](#sorting-algorithms)).
- **Rows:** a fixed `rowHeight`. The table fills the height it's given and builds only the
  visible rows, or lays out every row with `shrinkWrap: true` (for a short table inside a
  scrolling page). Horizontal rules, and a hover highlight under the mouse.
- **Scrolling or pages:** by default one scrolling list; with `onLoadMore` and `hasMore`, a
  load-more row (`loadMoreBuilder`) follows the rows and calls `onLoadMore` when it scrolls
  into view, never twice at once ("infinite scroll"). Or set `paging` to show X rows per page
  with a `KasuPager` under them (see [Pages](#pages)).
- **Footer and empty state:** an optional `footer` row after the last row (on the last page,
  when paged), and an `empty` widget under the header when there are no rows.
- **Row events, for context menus:** `onRowTap`, `onRowSecondaryTap` (right-click) and
  `onRowLongPress` give a `KasuRowEvent`: the row's `item`, its `rowIndex` in `rows` and
  `displayIndex` on screen, the `columnId` under the pointer, and the `globalPosition`,
  `localPosition` and pointer `kind`. On the web, while `onRowSecondaryTap` is set, the
  browser's own context menu is off as long as the mouse is over the table.
- **Style:** `KasuTableStyle` sets the rule, hover, header and sort-arrow colours and the cell
  padding; anything left null comes from the theme's `ColorScheme`. The table draws no border
  or background of its own.

## Example

```dart
import 'package:material_ui/material_ui.dart';
import 'package:kasu_table/kasu_table.dart';

typedef Bun = ({String name, int? minutes});

final columns = <KasuTableColumn<Bun>>[
  KasuTableColumn(
    id: 'name',
    header: const Text('Bun'),
    sortKey: (b) => b.name,
    cell: (context, b) => Text(b.name),
  ),
  KasuTableColumn(
    id: 'minutes',
    header: const Text('Rise (min)'),
    width: 120,
    sortKey: (b) => b.minutes, // nulls sort last
    alignment: AlignmentDirectional.centerEnd,
    cell: (context, b) => Text('${b.minutes ?? '—'}'),
  ),
];

Widget buns(List<Bun> rows) => KasuTable<Bun>(
  rows: rows,
  columns: columns, // build once and keep: a new list re-sorts every row
  footer: const Center(child: Text('That’s every bun.')),
  onRowSecondaryTap: (e) => showMenu<void>(
    context: context,
    position: RelativeRect.fromLTRB(
      e.globalPosition.dx, e.globalPosition.dy,
      e.globalPosition.dx, e.globalPosition.dy,
    ),
    items: [PopupMenuItem(child: Text('Bake ${e.item.name}'))],
  ),
);
```

(`context` in the example is the page's `BuildContext`.)

The table needs a bounded height unless `shrinkWrap` is true.

## Resizing columns

A column with `resizable: true` gets a handle on the end edge of its header cell (the right
edge, or the left one right to left), in the header only, so the rows keep their whole width:

- **Drag it** to make the column wider or narrower, between its `minWidth` and its `maxWidth`
  (unlimited by default). The flexible columns give way down to their own `minWidth`; past
  that, the table scrolls sideways.
- **With the keyboard:** the handle takes the focus; ← and → move it by 16 px.
- **A double tap** gives the column back its own width (its `width`, or its flexible share).
- A resized column keeps its width, as a fixed one does. A drag or a click on the handle never
  sorts the column; the rest of the header still does.

The table holds the widths while it lives. To keep them (in preferences, for example), start
from them with `initialColumnWidths` and save them from `onColumnResized`, which hears the
column's id and its width when a drag ends or a key moves it, or `null` after a double tap:

```dart
KasuTable<Bun>(
  rows: rows,
  columns: [
    KasuTableColumn(
      id: 'name',
      header: const Text('Bun'),
      resizable: true,
      minWidth: 120,
      maxWidth: 480,
      cell: (context, b) => Text(b.name),
    ),
    // …
  ],
  initialColumnWidths: saved, // Map<String, double>, by column id
  onColumnResized: (id, width) => width == null ? saved.remove(id) : saved[id] = width,
  resizeLabel: (id) => 'Resize: $id', // the handle's accessible name; English by default
);
```

The handle is drawn as a rule in `KasuTableStyle.ruleColor`, and in `resizeHandleColor` (the
scheme's `primary` by default) while it is hovered, focused or dragged. Screen readers hear it
as a slider with the column's width.

## Scrolling to a row

Give the table a `KasuTableController` and call `showRow` with the row's index in `rows` (where
the sort put it doesn't matter):

```dart
final rowsController = KasuTableController(); // kept in the page's state

KasuTable<Bun>(rows: rows, columns: columns, controller: rowsController);

// Later, when the page wants row 42 seen:
rowsController.showRow(42);                         // just enough, or not at all
rowsController.showRow(42, alignment: 0.5);         // in the middle
rowsController.showRow(42, duration: const Duration(milliseconds: 200)); // animated
```

- **Just enough:** without `alignment` the table scrolls only as far as it must: not at all when
  the row is in view, else until its top or its bottom meets the edge. With an `alignment` (0
  top, 1 bottom) the row is placed there, as far as the ends allow.
- **Pages:** a table with `KasuLocalPaging` goes to the row's page first, and tells
  `onPageChanged`.
- **`shrinkWrap` tables** don't scroll themselves: the page around them is scrolled instead
  (`Scrollable.ensureVisible`).
- **When:** call it once the row is laid out; for a row just added, after the next frame.
- **Limits:** a row out of range, or a controller no table is using, does nothing. A controller
  serves one table at a time.

## Pages

`paging` turns the table into pages of X rows with a pager bar under them (first / previous /
numbered pages / next / last, "26–50 of 120", and a rows-per-page picker). The bar stays full
width when wide columns scroll sideways, and fits itself to the space it has: it measures its
own text and drops the picker, then the numbered buttons ("Page 3 of 10" instead), then the
first/last buttons, down to "‹ 3 / 10 ›".

**All rows loaded: `KasuLocalPaging`.** The table sorts every row, then shows one page. It
keeps the page and the page size itself; a new sort goes back to page 1, and a new page size
keeps the first row in view.

```dart
KasuTable<Bun>(
  rows: allBuns,
  columns: columns,
  paging: KasuLocalPaging(
    pageSize: 25,                       // first page size
    pageSizeOptions: const [10, 25, 50, 100],
    onPageChanged: (page) {},           // from 0, e.g. to put it in the URL
  ),
);
```

**One page at a time from a server: `KasuRemotePaging`.** `rows` is the page you fetched. The
table shows it with the pager and asks for other pages through `onPageChanged`; set `loading`
while fetching (a thin progress bar, pager disabled). Headers don't reorder a page (a sorted
slice would mislead): they show the arrow and call `onSortChanged`, for the server to sort.
When the server doesn't give a total, pass `totalCount: null` and `hasNextPage`.

```dart
KasuTable<Entry>(
  rows: page.items,                     // e.g. startIndex = page * 50, limit = 50
  columns: columns,
  onSortChanged: (sort) => refetch(sort),
  paging: KasuRemotePaging(
    page: pageIndex,
    pageSize: 50,
    totalCount: page.totalRecordCount,  // or null + hasNextPage
    loading: isLoading,
    onPageChanged: (p) => fetchPage(p),
    onPageSizeChanged: (n) => fetchWithPageSize(n), // optional picker
  ),
);
```

`KasuPager` also works on its own, under any list. Its words come from `KasuPagerLabels`
(English by default), which also translates it.

## Sorting algorithms

When the table sorts its rows itself (not with `sortLocally: false` or `KasuRemotePaging`,
where a server sorts), the algorithm is a `KasuSorter`. Pick one for the whole table with
`KasuTable.sorter`, or for one column with `KasuTableColumn.sorter` (a column's wins):

```dart
KasuTable<Movie>(
  rows: movies,
  sorter: const KasuMergeSorter(),           // every column…
  columns: [
    KasuTableColumn(id: 'title', header: const Text('Title'),
        sortKey: (m) => m.title, cell: (c, m) => Text(m.title)),
    KasuTableColumn(id: 'added', header: const Text('Added'),
        sortKey: (m) => m.dateAdded,          // DateTime
        sorter: const KasuRadixSorter(),     // …except this one
        cell: (c, m) => Text('${m.dateAdded}')),
  ],
);
```

| Sorter | What | When |
| --- | --- | --- |
| `KasuSorter.standard` (default) | Dart's `List.sort` on the row indexes, ties broken by position | Any keys; a good default |
| `KasuMergeSorter` | Bottom-up merge sort, stable by construction, O(n log n) always | Any keys; predictable worst case |
| `KasuRadixSorter` | LSD radix sort (base 65,536) for whole numbers, `DateTime`s and `Duration`s, negatives included; `toInt:` maps your own key types | Large columns of numbers or dates |

Measured on the developer's PC, 200,000 random integers: standard 37 ms, merge 40 ms, radix 12 ms
on the Dart VM; 47, 49 and 14 ms compiled to JavaScript. Radix sort only takes whole numbers
whose spread fits in 2^53 (what a JavaScript number holds exactly); for anything else it
declines and the table uses the standard sort.

### Bringing your own algorithm

Extend `KasuSorter` and implement `name` and `sort`; override `canSort` if your algorithm only
handles some keys. The table already takes care of rows with a null key (it puts them last,
in their own order, in both directions), so `sort` only ever sees non-null keys:

```dart
class InsertionSorter extends KasuSorter {
  const InsertionSorter();

  @override
  String get name => 'insertion';

  // Optional: say no to keys you can't sort; the table then uses
  // KasuSorter.standard.
  @override
  bool canSort(List<Comparable<Object>> keys) => keys.length <= 2000;

  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final order = <int>[];
    for (var i = 0; i < keys.length; i++) {
      var at = order.length;
      while (at > 0) {
        final c = keys[order[at - 1]].compareTo(keys[i]);
        if (ascending ? c <= 0 : c >= 0) break; // equal keys stay in order
        at--;
      }
      order.insert(at, i);
    }
    return order;
  }
}
```

The contract `sort` must keep:

1. Return a **permutation** of `0 … keys.length - 1`: each index of `keys` exactly once, in
   display order.
2. **In order:** ascending by `compareTo` when `ascending`, else descending.
3. **Stable in both directions:** equal keys keep increasing index order. Sorting down is
   not "sort up, then reverse" (that flips ties).

Check an implementation in your tests with `checkSorter`, from `package:kasu_table/testing.dart`.
It sorts a set of samples both ways (empty, one key, all equal, sorted, reversed, duplicates,
negatives, large numbers, strings, dates, 5,000 random numbers, plus your own) and returns what
went wrong:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/testing.dart';

void main() {
  test('insertion sort keeps the contract', () {
    expect(checkSorter(const InsertionSorter()), isEmpty);
  });
  test('radix sort takes every number sample', () {
    expect(
      checkSorter(const KasuRadixSorter(), mustSort: (sample) => sample != 'strings'),
      isEmpty,
    );
  });
}
```

If a sorter still returns something that isn't a permutation, debug builds fail an assertion
naming it, and release builds fall back to the standard sort rather than show missing or
repeated rows.

## Working on it

```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
```

## AI usage disclosure

This package was made using AI tools. Its code, tests and documentation were written with
Claude (Anthropic's AI model), through Claude Code, at the direction of the repository's
owner.

## Licence

MIT. See [LICENSE](LICENSE).
