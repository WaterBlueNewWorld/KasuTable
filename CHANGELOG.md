# Changelog

## 1.5.0

### Changed

- **Flutter's Material library from `material_ui`.** Flutter 3.50 deprecates
  `package:flutter/material.dart` in favour of the `material_ui` package, so kasu_table now
  imports `package:material_ui/material_ui.dart` and depends on `material_ui` ^1.12.0. It
  needs Flutter 3.47 or later (Dart 3.13).

Nothing changes in the API.

## 1.4.0

### Added

- **Scrolling to a row.** `KasuTableController`, given as `KasuTable.controller`, and its
  `showRow(rowIndex)`: the row (by its index in `rows`, wherever the sort put it) is brought into
  view, just enough or at an `alignment`, jumped to or animated (`duration`, `curve`), never past
  the ends. A table with `KasuLocalPaging` goes to the row's page first; a `shrinkWrap` table
  scrolls the page around it.

Nothing changes for a table without a controller.

## 1.3.0

### Added

- **Resizable columns, opt in.** `KasuTableColumn.resizable` puts a handle on the end edge of
  the column's header: drag it, or focus it and press ← or → (16 px), between the column's
  `minWidth` and its new `maxWidth`; a double tap gives the column back its own width. The
  flexible columns give way down to their minimums, then the table scrolls sideways. A drag or
  a click on the handle never sorts. Right to left, the handle is on the left edge.
- `KasuTable.initialColumnWidths` and `KasuTable.onColumnResized`, to keep the widths the user
  chose (the width when a drag ends or a key moves it; `null` after a double tap).
- `KasuTable.resizeLabel`, the handle's accessible name (English by default); screen readers
  hear the handle as a slider with the column's width.
- `KasuTableStyle.resizeHandleColor`: the handle while hovered, focused or dragged (the
  scheme's `primary` by default).
- `columnWidths` takes `overrides`: widths by column id, each kept within the column's limits
  and counted as fixed.

Nothing changes for a table whose columns don't opt in.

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
