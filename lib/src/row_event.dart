import 'package:flutter/gestures.dart';

/// A right-click, long-press or tap on a [KasuTable] row: which row, which
/// column, and where. Enough to open a context menu at the pointer.
///
/// Mirrors what Syncfusion's DataGrid gave with `onCellSecondaryTap` and
/// `onCellLongPress` (row, column, positions, pointer kind), plus the row's
/// item itself.
class KasuRowEvent<T> {
  /// Creates an event.
  const KasuRowEvent({
    required this.item,
    required this.rowIndex,
    required this.displayIndex,
    required this.columnId,
    required this.globalPosition,
    required this.localPosition,
    required this.kind,
  });

  /// The row's item.
  final T item;

  /// The item's index in [KasuTable.rows] (unaffected by sorting).
  final int rowIndex;

  /// The row's position on screen, from the top (after sorting).
  final int displayIndex;

  /// The column under the pointer ([KasuTableColumn.id]), or null when it
  /// isn't over one (past the last column).
  final String? columnId;

  /// Where the pointer was, in global coordinates: where to put a menu.
  final Offset globalPosition;

  /// Where the pointer was within the row.
  final Offset localPosition;

  /// Mouse, touch, stylus… A long-press from touch usually wants a bottom
  /// sheet; a right-click a popup menu.
  final PointerDeviceKind? kind;

  @override
  String toString() =>
      'KasuRowEvent(row $rowIndex, shown $displayIndex, column $columnId, '
      '${kind?.name})';
}
