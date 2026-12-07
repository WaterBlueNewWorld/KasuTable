import 'package:flutter/widgets.dart';

import 'sorter.dart';

/// One column of a [KasuTable]: its header, how a cell draws a row's item,
/// its width, and (optionally) the value it sorts by.
///
/// Build a table's columns once per layout and keep them (for example in
/// the page's state): a new column list re-sorts and redraws every row.
@immutable
class KasuTableColumn<T> {
  /// Creates a column.
  const KasuTableColumn({
    required this.id,
    required this.header,
    required this.cell,
    this.width,
    this.minWidth = 120,
    this.flex = 1,
    this.sortKey,
    this.sorter,
    this.alignment = AlignmentDirectional.centerStart,
    this.resizable = false,
    this.maxWidth = double.infinity,
  }) : assert(maxWidth >= minWidth, 'maxWidth must not be under minWidth.');

  /// Unique within the table. Reported in [KasuRowEvent.columnId] and
  /// [KasuTableSort.columnId].
  final String id;

  /// What the header shows (usually a [Text]). The table adds the padding,
  /// the alignment and, while sorted by this column, an arrow.
  final Widget header;

  /// Draws the cell for one row's item.
  final Widget Function(BuildContext context, T item) cell;

  /// A fixed width in logical pixels; null makes the column flexible: it
  /// shares the width the fixed columns leave by [flex], never going under
  /// [minWidth].
  final double? width;

  /// Narrowest a flexible column gets. When the minimums don't fit, the
  /// table scrolls sideways.
  final double minWidth;

  /// A flexible column's share of the width left (2 gets twice what 1
  /// gets).
  final int flex;

  /// The value rows sort by when the header is tapped; null makes the
  /// column unsortable. Rows whose value is null always sort last, in both
  /// directions, and equal values keep their original order.
  final Comparable<Object>? Function(T item)? sortKey;

  /// The algorithm that sorts this column, overriding the table's
  /// (`KasuTable.sorter`); null uses the table's. For example
  /// [KasuRadixSorter] for a column of numbers or dates. See [KasuSorter].
  final KasuSorter? sorter;

  /// Where the header and the cells sit inside the column.
  final AlignmentGeometry alignment;

  /// Whether the user can resize this column by dragging the end edge of its
  /// header (see [KasuTable.onColumnResized]). A resized column keeps the
  /// width it was given, as a fixed one does, between [minWidth] and
  /// [maxWidth].
  final bool resizable;

  /// Widest the user can make a [resizable] column.
  final double maxWidth;

  /// Whether tapping the header sorts by this column.
  bool get sortable => sortKey != null;
}

/// The order a [KasuTable] shows: by [columnId], up or down. No sort (null)
/// means the rows' own order.
@immutable
class KasuTableSort {
  /// Creates a sort.
  const KasuTableSort(this.columnId, {this.ascending = true});

  /// The column sorted by.
  final String columnId;

  /// Smallest first.
  final bool ascending;

  /// The next state when the same header is tapped again: up, then down,
  /// then back to no sort (null).
  KasuTableSort? get next =>
      ascending ? KasuTableSort(columnId, ascending: false) : null;

  @override
  bool operator ==(Object other) =>
      other is KasuTableSort &&
      other.columnId == columnId &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(columnId, ascending);

  @override
  String toString() => 'KasuTableSort($columnId, ${ascending ? 'up' : 'down'})';
}

/// Each column's width in a table [total] px wide: fixed columns get their
/// [KasuTableColumn.width]; the rest share what's left by
/// [KasuTableColumn.flex], never under [KasuTableColumn.minWidth].
///
/// Rounding leftovers go to the first flexible column, so the columns meet
/// the right edge exactly. If the minimums don't fit, the widths add up to
/// more than [total] and the table scrolls sideways. An infinite [total]
/// (unbounded width) gives flexible columns their minimum.
///
/// [overrides] are widths the user gave columns, by
/// [KasuTableColumn.id]: such a column counts as fixed at that width, kept
/// between its [KasuTableColumn.minWidth] and [KasuTableColumn.maxWidth],
/// and the flexible ones share what is left.
List<double> columnWidths<T>(
  List<KasuTableColumn<T>> columns,
  double total, {
  Map<String, double> overrides = const {},
}) {
  double? fixedOf(KasuTableColumn<T> c) =>
      overrides[c.id]?.clamp(c.minWidth, c.maxWidth) ?? c.width;
  final fixed = columns.fold<double>(0, (s, c) => s + (fixedOf(c) ?? 0));
  final flexTotal = columns
      .where((c) => fixedOf(c) == null)
      .fold<int>(0, (s, c) => s + c.flex);
  final left = total.isFinite ? (total - fixed).clamp(0.0, total) : 0.0;
  final widths = [
    for (final c in columns)
      fixedOf(c) ??
          (flexTotal == 0
              ? c.minWidth
              : (left * c.flex / flexTotal).floorToDouble().clamp(
                  c.minWidth,
                  double.infinity,
                )),
  ];
  final used = widths.fold<double>(0, (s, w) => s + w);
  final first = columns.indexWhere((c) => fixedOf(c) == null);
  if (first >= 0 && total.isFinite && used < total) {
    widths[first] += total - used;
  }
  return widths;
}

/// The display order of [rows] under [sort]: indexes into [rows].
///
/// Rows whose key is null go last, in their own order, both ways; the
/// others are ordered by the column's [KasuTableColumn.sorter], else
/// [sorter] (stable, ties in their own order; see [KasuSorter]). Without a
/// sort, or for an unknown or unsortable column, the rows' own order.
List<int> sortedIndexes<T>(
  List<T> rows,
  List<KasuTableColumn<T>> columns,
  KasuTableSort? sort, {
  KasuSorter sorter = KasuSorter.standard,
}) {
  final all = List<int>.generate(rows.length, (i) => i);
  if (sort == null) return all;
  final column = columns.where((c) => c.id == sort.columnId).firstOrNull;
  final key = column?.sortKey;
  if (key == null) return all;
  final withKey = <int>[];
  final keys = <Comparable<Object>>[];
  final withoutKey = <int>[];
  for (var i = 0; i < rows.length; i++) {
    final k = key(rows[i]);
    if (k == null) {
      withoutKey.add(i);
    } else {
      withKey.add(i);
      keys.add(k);
    }
  }
  final order = orderWith(
    column!.sorter ?? sorter,
    keys,
    ascending: sort.ascending,
  );
  return [for (final i in order) withKey[i], ...withoutKey];
}
