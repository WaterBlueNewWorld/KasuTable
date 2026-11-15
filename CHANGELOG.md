# Changelog

## 1.2.0

First release on pub.dev.

### Table (`KasuTable`)

- Columns (`KasuTableColumn`) with a fixed `width`, or a `flex` share of the remaining
  width with a `minWidth`; when the minimums don't fit, the header and rows scroll sideways
  together.
- Sorting by tapping a sortable header (one with a `sortKey`): ascending, descending, then
  back to the original order. Nulls sort last in both directions and equal values keep their
  order. `initialSort`, `onSortChanged`, and `sortLocally: false` for server-side sorting.
- Fixed `rowHeight` with virtualised rows (only visible rows are built), or `shrinkWrap: true`
  to lay out every row inside a scrolling page.
- Horizontal rules and a hover highlight.
- Infinite scroll: `onLoadMore`, `hasMore` and `loadMoreBuilder`; `onLoadMore` is never called
  twice at once.
- Optional `footer` row and `empty` widget.
- Row events for context menus: `onRowTap`, `onRowSecondaryTap` and `onRowLongPress`, each
  giving a `KasuRowEvent` (item, row and display index, column under the pointer, global and
  local position, pointer kind). On the web the browser's context menu is suppressed over the
  table while `onRowSecondaryTap` is set.
- `KasuTableStyle` for rule, hover, header and sort-arrow colours and cell padding, falling
  back to the theme's `ColorScheme`.

### Pages

- `KasuLocalPaging`: the table sorts all rows and shows one page at a time, keeping the page
  and page size itself.
- `KasuRemotePaging`: shows a page fetched from a server and asks for other pages through
  `onPageChanged`, with a `loading` state and optional unknown total (`totalCount: null` plus
  `hasNextPage`).
- `KasuPager`: first / previous / numbered / next / last buttons, a range label and a
  rows-per-page picker. It adapts to the available width by dropping the picker, then the
  numbered buttons, then the first/last buttons. Usable on its own; text comes from
  `KasuPagerLabels` (English by default, translatable).

### Sorting algorithms

- Pluggable `KasuSorter`, set per table (`KasuTable.sorter`) or per column
  (`KasuTableColumn.sorter`).
- Built in: `KasuSorter.standard` (default), `KasuMergeSorter` (stable bottom-up merge sort)
  and `KasuRadixSorter` (LSD radix sort for integers, `DateTime`s and `Duration`s, with a
  `toInt:` mapper for custom keys).
- A sorter that returns an invalid permutation fails an assertion in debug builds and falls
  back to the standard sort in release builds.
- `package:kasu_table/testing.dart` exports `checkSorter` to test a custom sorter against the
  contract.
