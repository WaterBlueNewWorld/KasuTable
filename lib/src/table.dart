import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'column.dart';
import 'pager.dart';
import 'paging.dart';
import 'row_event.dart';
import 'sorter.dart';
import 'style.dart';

/// A data table: a header row with tap-to-sort, rows of a fixed height,
/// horizontal rules, a hover highlight, an optional footer, scrolling or
/// paged rows, and row tap / right-click / long-press events.
///
/// - **Size:** fills the height it's given and scrolls its rows itself
///   (only the visible rows are built), unless [shrinkWrap] is true: then
///   it lays out every row, for a short table inside a scrolling page.
///   Columns wider than the space scroll sideways, header included.
/// - **Sorting:** tapping a sortable header sorts up, again down, a third
///   time back to the rows' own order ([KasuTableSort.next]). Nulls sort
///   last both ways; ties keep their order. New [rows] keep the sort. The
///   algorithm is [sorter] (or a column's own), any [KasuSorter]. With
///   [sortLocally] false (or [KasuRemotePaging]) the table only shows the
///   arrow and reports [onSortChanged], for a server to sort.
/// - **Scrolling or pages:** without [paging], one scrolling list; with
///   [onLoadMore] and [hasMore], a [loadMoreBuilder] row follows the last
///   row and runs [onLoadMore] when it scrolls into view (once at a time).
///   With [paging], X rows per page and a [KasuPager] under them:
///   [KasuLocalPaging] pages rows that are all loaded, [KasuRemotePaging]
///   shows the page the owner fetched.
/// - **Empty:** [empty] shows under the header when there are no rows.
/// - **Context menus:** [onRowSecondaryTap] (right-click) and
///   [onRowLongPress] report the row's item, the column and the pointer
///   position. On the web, the browser's own context menu is off while the
///   mouse is over the rows, but only when [onRowSecondaryTap] is set.
/// - **Resizing columns:** a [KasuTableColumn.resizable] column has a handle
///   on the end edge of its header: drag it, or focus it and use ← and →
///   (16 px a press); a double tap gives the column back its own width. A
///   resized column keeps its width and the flexible ones share what is
///   left. Start from widths kept before with [initialColumnWidths], and
///   keep new ones with [onColumnResized].
///
/// Colours follow the surrounding theme ([KasuTableStyle]); the table draws
/// no card or border of its own, so the app can frame it.
class KasuTable<T> extends StatefulWidget {
  /// Creates a table.
  const KasuTable({
    super.key,
    required this.rows,
    required this.columns,
    this.rowHeight = 56,
    this.headerHeight = 48,
    this.footer,
    this.footerHeight = 56,
    this.shrinkWrap = false,
    this.paging,
    this.pagerHeight = 56,
    this.onLoadMore,
    this.hasMore = false,
    this.loadMoreBuilder,
    this.loadMoreHeight = 64,
    this.empty,
    this.onRowTap,
    this.onRowSecondaryTap,
    this.onRowLongPress,
    this.initialSort,
    this.onSortChanged,
    this.sortLocally = true,
    this.sorter = KasuSorter.standard,
    this.style = const KasuTableStyle(),
    this.initialColumnWidths = const {},
    this.onColumnResized,
    this.resizeLabel = _resizeLabel,
    this.controller,
  }) : assert(
         paging == null || onLoadMore == null,
         'Paged tables have a pager; load-more is for scrolling tables.',
       );

  /// The items, one per row, in their own (unsorted) order. With
  /// [KasuRemotePaging], only the current page's items.
  final List<T> rows;

  /// The columns, left to right.
  final List<KasuTableColumn<T>> columns;

  /// Height of every row.
  final double rowHeight;

  /// Height of the header row.
  final double headerHeight;

  /// Shown after the last row (for example "That's everything"). In a paged
  /// table, only on the last page.
  final Widget? footer;

  /// Height of [footer].
  final double footerHeight;

  /// Lay out every row (of the page) instead of scrolling.
  final bool shrinkWrap;

  /// Split the rows into pages, with a pager under them; null for one
  /// scrolling list.
  final KasuPaging? paging;

  /// Height of the pager bar.
  final double pagerHeight;

  /// Loads more rows; runs when the load-more row comes into view while
  /// [hasMore]. Not called again until it completes. Scrolling tables
  /// only (no [paging]).
  final Future<void> Function()? onLoadMore;

  /// More rows can be loaded.
  final bool hasMore;

  /// Draws the load-more row (a spinner). Default: a small
  /// [CircularProgressIndicator].
  final WidgetBuilder? loadMoreBuilder;

  /// Height of the load-more row.
  final double loadMoreHeight;

  /// Shown under the header when there are no rows (not while a remote
  /// page loads). Null shows nothing.
  final Widget? empty;

  /// A row was tapped (or clicked). Null leaves taps to the cells.
  final void Function(KasuRowEvent<T> event)? onRowTap;

  /// A row was right-clicked (secondary button).
  final void Function(KasuRowEvent<T> event)? onRowSecondaryTap;

  /// A row was long-pressed (touch, or a held mouse button).
  final void Function(KasuRowEvent<T> event)? onRowLongPress;

  /// The order to start with; null for the rows' own order.
  final KasuTableSort? initialSort;

  /// Called when a header tap changes the order (null: back to the rows'
  /// own order).
  final void Function(KasuTableSort? sort)? onSortChanged;

  /// Whether the table sorts [rows] itself. False (or [KasuRemotePaging])
  /// shows rows as given and only reports the sort, for a server to apply.
  final bool sortLocally;

  /// The algorithm the table sorts with (when it sorts itself), unless a
  /// column has its own [KasuTableColumn.sorter]. Default
  /// [KasuSorter.standard]; [KasuMergeSorter] and [KasuRadixSorter] come
  /// with the package, and any [KasuSorter] can be plugged in.
  final KasuSorter sorter;

  /// Colours and padding.
  final KasuTableStyle style;

  /// Widths the user gave [KasuTableColumn.resizable] columns before, by
  /// [KasuTableColumn.id] (as [onColumnResized] reported them). Read when
  /// the table is first built.
  final Map<String, double> initialColumnWidths;

  /// A resizable column was given a new width: when a drag ends or a key
  /// moves it, with the width; after a double tap gives it its own width
  /// back, with null. For keeping the widths (see [initialColumnWidths]).
  final void Function(String columnId, double? width)? onColumnResized;

  /// The accessible name of a column's resize handle, from its id (for
  /// example `Resize: Name`). English by default.
  final String Function(String columnId) resizeLabel;

  static String _resizeLabel(String columnId) => 'Resize column $columnId';

  /// Moves the table from outside (see [KasuTableController.showRow]).
  final KasuTableController? controller;

  @override
  State<KasuTable<T>> createState() => _KasuTableState<T>();
}

/// Moves a [KasuTable] from outside the table: pass it as
/// [KasuTable.controller], then call [showRow]. A controller serves one
/// table at a time; it does nothing while no table is using it.
class KasuTableController {
  _KasuTableState<dynamic>? _table;

  /// Whether a table is using it.
  bool get hasTable => _table != null;

  /// Scrolls the table so that the row whose index in [KasuTable.rows] is
  /// [rowIndex] is in view, wherever the sort put it. A table with
  /// [KasuLocalPaging] first goes to the row's page (telling
  /// [KasuLocalPaging.onPageChanged]).
  ///
  /// Without [alignment] it scrolls just enough: not at all when the row
  /// is already in view, else until its top or its bottom meets the edge.
  /// With one, the row is placed there: 0 at the top, 1 at the bottom, 0.5
  /// in the middle. [duration] zero jumps; longer animates with [curve].
  ///
  /// A scrolling table moves its own rows. A [KasuTable.shrinkWrap] table
  /// moves the page that scrolls around it ([Scrollable.ensureVisible]).
  /// Out of range, or with no table, nothing happens. Call it once the row
  /// is laid out: for a row just added, after the next frame.
  Future<void> showRow(
    int rowIndex, {
    double? alignment,
    Duration duration = Duration.zero,
    Curve curve = Curves.easeInOut,
  }) async {
    assert(
      alignment == null || (alignment >= 0 && alignment <= 1),
      'alignment goes from 0 (top) to 1 (bottom).',
    );
    await _table?._showRow(
      rowIndex,
      alignment: alignment,
      duration: duration,
      curve: curve,
    );
  }

  void _attach(_KasuTableState<dynamic> table) {
    assert(
      _table == null || _table == table,
      'A KasuTableController serves one table at a time.',
    );
    _table = table;
  }

  void _detach(_KasuTableState<dynamic> table) {
    if (_table == table) _table = null;
  }
}

class _KasuTableState<T> extends State<KasuTable<T>> {
  late KasuTableSort? _sort = widget.initialSort;
  List<int>? _order;
  bool _loadingMore = false;
  final _vertical = ScrollController();
  final _horizontal = ScrollController();

  /// Widths the user gave columns, by id.
  late final Map<String, double> _resized = {...widget.initialColumnWidths};

  // Local paging state.
  int _page = 0;
  int _pageSize = 25;

  /// The rows built now, by their index in rows: where a shrink-wrapped
  /// table finds a row to show ([KasuTableController.showRow]).
  final _builtRows = <int, BuildContext>{};

  @override
  void initState() {
    super.initState();
    if (widget.paging case final KasuLocalPaging local) {
      _page = local.initialPage;
      _pageSize = local.pageSize;
    }
    widget.controller?._attach(this);
  }

  /// Brings the row at [rowIndex] in rows into view: see
  /// [KasuTableController.showRow].
  Future<void> _showRow(
    int rowIndex, {
    double? alignment,
    required Duration duration,
    required Curve curve,
  }) async {
    // Out of range too: not among them.
    final displayIndex = _rowsInOrder.indexOf(rowIndex);
    if (displayIndex < 0) return;
    var place = displayIndex;
    if (widget.paging is KasuLocalPaging) {
      final page = displayIndex ~/ _pageSize;
      place = displayIndex % _pageSize;
      if (page != _localPage) {
        _goToLocalPage(page);
        // The page's rows are laid out first.
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
    }
    if (widget.shrinkWrap) {
      // Every row is laid out in the page's own scroll: that scroll moves.
      final row = _builtRows[rowIndex];
      if (row == null || !row.mounted) return;
      if (alignment != null) {
        await Scrollable.ensureVisible(
          row,
          alignment: alignment,
          duration: duration,
          curve: curve,
        );
        return;
      }
      // Just enough: its end into view if it is below, its start if above.
      await Scrollable.ensureVisible(
        row,
        duration: duration,
        curve: curve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      if (!row.mounted) return;
      await Scrollable.ensureVisible(
        row,
        duration: duration,
        curve: curve,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
      return;
    }
    if (!_vertical.hasClients) return;
    final position = _vertical.position;
    final height = widget.rowHeight;
    final top = place * height;
    final view = position.viewportDimension;
    final double target;
    if (alignment != null) {
      target = top - alignment * (view - height);
    } else if (top < position.pixels) {
      target = top;
    } else if (top + height > position.pixels + view) {
      target = top + height - view;
    } else {
      return;
    }
    final to = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to == position.pixels) return;
    if (duration == Duration.zero) {
      _vertical.jumpTo(to);
    } else {
      await _vertical.animateTo(to, duration: duration, curve: curve);
    }
  }

  bool get _sortsItself =>
      widget.sortLocally && widget.paging is! KasuRemotePaging;

  /// Display order of all rows (indexes into rows), worked out when first
  /// needed.
  List<int> get _rowsInOrder => _order ??= _sortsItself
      ? sortedIndexes(widget.rows, widget.columns, _sort, sorter: widget.sorter)
      : List<int>.generate(widget.rows.length, (i) => i);

  int get _localPageCount =>
      math.max(1, (widget.rows.length + _pageSize - 1) ~/ _pageSize);

  /// The local page, kept inside the pages there are now.
  int get _localPage => math.min(_page, _localPageCount - 1);

  /// The rows on screen (indexes into rows), in order.
  List<int> get _visible {
    final order = _rowsInOrder;
    if (widget.paging is! KasuLocalPaging) return order;
    final start = _localPage * _pageSize;
    return order.sublist(start, math.min(order.length, start + _pageSize));
  }

  bool get _onLastPage => switch (widget.paging) {
    null => true,
    KasuLocalPaging() => _localPage == _localPageCount - 1,
    final KasuRemotePaging r =>
      r.totalCount == null
          ? !r.hasNextPage
          : (r.page + 1) * r.pageSize >= r.totalCount!,
  };

  @override
  void didUpdateWidget(KasuTable<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (!identical(old.rows, widget.rows) ||
        !identical(old.columns, widget.columns) ||
        old.sortLocally != widget.sortLocally ||
        old.sorter != widget.sorter ||
        old.paging.runtimeType != widget.paging.runtimeType) {
      _order = null;
    }
    final paging = widget.paging;
    final before = old.paging;
    if (paging is KasuLocalPaging &&
        (before is! KasuLocalPaging || before.pageSize != paging.pageSize)) {
      _pageSize = paging.pageSize;
      _page = before is KasuLocalPaging ? 0 : paging.initialPage;
    }
    if (paging is KasuRemotePaging &&
        before is KasuRemotePaging &&
        before.page != paging.page) {
      _scrollToTop();
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_vertical.hasClients) _vertical.jumpTo(0);
  }

  void _tapHeader(KasuTableColumn<T> column) {
    final sort = _sort;
    final next = sort != null && sort.columnId == column.id
        ? sort.next
        : KasuTableSort(column.id);
    setState(() {
      _sort = next;
      _order = null;
      // A new order starts from its first page.
      if (widget.paging is KasuLocalPaging && _page != 0) {
        _page = 0;
        (widget.paging! as KasuLocalPaging).onPageChanged?.call(0);
      }
    });
    _scrollToTop();
    widget.onSortChanged?.call(next);
  }

  /// While a handle is dragged: the column drawn at [width] (the handle
  /// keeps it within the column's least and most).
  void _resizeTo(KasuTableColumn<T> column, double width) =>
      setState(() => _resized[column.id] = width);

  /// A drag let go, or a key pressed: the column kept at [width].
  void _resizeDone(KasuTableColumn<T> column, double width) {
    _resizeTo(column, width);
    widget.onColumnResized?.call(column.id, width);
  }

  /// A double tap: the column's own width back.
  void _resizeReset(KasuTableColumn<T> column) {
    setState(() => _resized.remove(column.id));
    widget.onColumnResized?.call(column.id, null);
  }

  void _goToLocalPage(int page) {
    final local = widget.paging! as KasuLocalPaging;
    setState(() => _page = page);
    _scrollToTop();
    local.onPageChanged?.call(page);
  }

  void _setLocalPageSize(int size) {
    final local = widget.paging! as KasuLocalPaging;
    // Keep the first row on screen in view.
    final first = _localPage * _pageSize;
    setState(() {
      _pageSize = size;
      _page = first ~/ size;
    });
    _scrollToTop();
    local.onPageSizeChanged?.call(size);
    local.onPageChanged?.call(_page);
  }

  Future<void> _loadMore() async {
    final load = widget.onLoadMore;
    if (_loadingMore || !widget.hasMore || load == null) return;
    _loadingMore = true;
    try {
      await load();
    } finally {
      _loadingMore = false;
    }
  }

  bool get _showsLoadMore =>
      widget.paging == null && widget.hasMore && widget.onLoadMore != null;

  bool get _remoteLoading => switch (widget.paging) {
    final KasuRemotePaging r => r.loading,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final style = widget.style.resolve(Theme.of(context).colorScheme);
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final widths = columnWidths(
            widget.columns,
            constraints.maxWidth,
            overrides: _resized,
          );
          final total = widths.fold<double>(0, (s, w) => s + w);
          final fits =
              !constraints.maxWidth.isFinite ||
              total <= constraints.maxWidth + 0.5;
          final width = fits && constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : total;
          final visible = _visible;
          final header = _Header<T>(
            columns: widget.columns,
            widths: widths,
            height: widget.headerHeight,
            sort: _sort,
            style: style,
            onTap: _tapHeader,
            onResize: _resizeTo,
            onResizeDone: _resizeDone,
            onResizeReset: _resizeReset,
            resizeLabel: widget.resizeLabel,
          );
          final showEmpty =
              visible.isEmpty && widget.empty != null && !_remoteLoading;
          final footer = widget.footer != null && _onLastPage;
          Widget grid = SizedBox(
            width: width,
            child: widget.shrinkWrap
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      if (_remoteLoading)
                        const LinearProgressIndicator(minHeight: 2),
                      if (showEmpty) _emptyArea(),
                      for (var i = 0; i < visible.length; i++)
                        _rowAt(visible, i, widths, style),
                      if (_showsLoadMore) _loadMoreRow(),
                      if (footer) _footerRow(),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: showEmpty
                                  ? Align(
                                      alignment: Alignment.topCenter,
                                      child: _emptyArea(),
                                    )
                                  : _list(visible, widths, style, footer),
                            ),
                            if (_remoteLoading)
                              const Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: LinearProgressIndicator(minHeight: 2),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
          grid = _MenuGuard(
            enabled: widget.onRowSecondaryTap != null,
            child: grid,
          );
          if (!fits) {
            grid = SingleChildScrollView(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              child: grid,
            );
          }
          final pager = _pagerBar(style);
          if (pager == null) return grid;
          // The pager stays full width, outside the sideways scroll.
          return widget.shrinkWrap
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [grid, pager],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: grid),
                    pager,
                  ],
                );
        },
      ),
    );
  }

  Widget? _pagerBar(KasuTableStyle style) {
    final paging = widget.paging;
    final Widget pager;
    switch (paging) {
      case null:
        return null;
      case final KasuLocalPaging local:
        pager = KasuPager(
          page: _localPage,
          pageSize: _pageSize,
          totalCount: widget.rows.length,
          onPageChanged: _goToLocalPage,
          pageSizeOptions: local.pageSizeOptions,
          onPageSizeChanged: local.showPageSizePicker
              ? _setLocalPageSize
              : null,
          labels: local.labels,
        );
      case final KasuRemotePaging remote:
        pager = KasuPager(
          page: remote.page,
          pageSize: remote.pageSize,
          totalCount: remote.totalCount,
          hasNextPage: remote.hasNextPage,
          pageItemCount: widget.rows.length,
          onPageChanged: remote.onPageChanged,
          pageSizeOptions: remote.pageSizeOptions,
          onPageSizeChanged: remote.onPageSizeChanged,
          enabled: !remote.loading,
          labels: remote.labels,
        );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: style.ruleColor!)),
      ),
      child: SizedBox(height: widget.pagerHeight, child: pager),
    );
  }

  Widget _emptyArea() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    child: widget.empty,
  );

  Widget _list(
    List<int> visible,
    List<double> widths,
    KasuTableStyle style,
    bool footer,
  ) {
    final rows = visible.length;
    final loadMore = _showsLoadMore;
    return ListView.builder(
      controller: _vertical,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: rows + (loadMore ? 1 : 0) + (footer ? 1 : 0),
      itemExtentBuilder: (i, _) {
        if (i < rows) return widget.rowHeight;
        if (loadMore && i == rows) return widget.loadMoreHeight;
        return widget.footerHeight;
      },
      itemBuilder: (context, i) {
        if (i < rows) return _rowAt(visible, i, widths, style);
        if (loadMore && i == rows) return _loadMoreRow();
        return _footerRow();
      },
    );
  }

  Widget _rowAt(
    List<int> visible,
    int displayIndex,
    List<double> widths,
    KasuTableStyle style,
  ) {
    final rowIndex = visible[displayIndex];
    return _Row<T>(
      // Keyed by the item's index, so hover state follows it when sorted.
      key: ValueKey<int>(rowIndex),
      item: widget.rows[rowIndex],
      rowIndex: rowIndex,
      displayIndex: displayIndex,
      columns: widget.columns,
      widths: widths,
      height: widget.rowHeight,
      style: style,
      onTap: widget.onRowTap,
      onSecondaryTap: widget.onRowSecondaryTap,
      onLongPress: widget.onRowLongPress,
      builtRows: _builtRows,
    );
  }

  Widget _loadMoreRow() => SizedBox(
    height: widget.loadMoreHeight,
    child: _LoadMoreTrigger(
      onShown: _loadMore,
      child:
          widget.loadMoreBuilder?.call(context) ??
          const Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ),
    ),
  );

  Widget _footerRow() =>
      SizedBox(height: widget.footerHeight, child: widget.footer);
}

class _Header<T> extends StatelessWidget {
  const _Header({
    required this.columns,
    required this.widths,
    required this.height,
    required this.sort,
    required this.style,
    required this.onTap,
    required this.onResize,
    required this.onResizeDone,
    required this.onResizeReset,
    required this.resizeLabel,
  });

  final List<KasuTableColumn<T>> columns;
  final List<double> widths;
  final double height;
  final KasuTableSort? sort;
  final KasuTableStyle style;
  final void Function(KasuTableColumn<T> column) onTap;
  final void Function(KasuTableColumn<T> column, double width) onResize;
  final void Function(KasuTableColumn<T> column, double width) onResizeDone;
  final void Function(KasuTableColumn<T> column) onResizeReset;
  final String Function(String columnId) resizeLabel;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.headerColor,
        border: Border(bottom: BorderSide(color: style.ruleColor!)),
      ),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final (i, c) in columns.indexed)
              SizedBox(
                width: widths[i],
                child: c.resizable
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          _cell(c),
                          // On the end edge, over the cell (and its tap to
                          // sort), inside the header only: the rows keep
                          // all of their width.
                          PositionedDirectional(
                            top: 0,
                            bottom: 0,
                            end: 0,
                            width: _ResizeHandle.thickness,
                            child: _ResizeHandle(
                              key: ValueKey('kasu-resize-${c.id}'),
                              width: widths[i],
                              min: c.minWidth,
                              max: c.maxWidth,
                              label: resizeLabel(c.id),
                              style: style,
                              onMove: (w) => onResize(c, w),
                              onDone: (w) => onResizeDone(c, w),
                              onReset: () => onResizeReset(c),
                            ),
                          ),
                        ],
                      )
                    : _cell(c),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(KasuTableColumn<T> c) {
    final sorted = sort?.columnId == c.id ? sort : null;
    final content = Padding(
      padding: style.cellPadding,
      child: Align(
        alignment: c.alignment,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: c.header),
            if (sorted != null) ...[
              const SizedBox(width: 4),
              Icon(
                sorted.ascending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 16,
                color: style.sortIconColor,
              ),
            ],
          ],
        ),
      ),
    );
    if (!c.sortable) return content;
    return Semantics(
      button: true,
      value: sorted == null
          ? null
          : (sorted.ascending ? 'sorted ascending' : 'sorted descending'),
      child: InkWell(onTap: () => onTap(c), child: content),
    );
  }
}

class _Row<T> extends StatefulWidget {
  const _Row({
    super.key,
    required this.item,
    required this.rowIndex,
    required this.displayIndex,
    required this.columns,
    required this.widths,
    required this.height,
    required this.style,
    this.onTap,
    this.onSecondaryTap,
    this.onLongPress,
    required this.builtRows,
  });

  /// Where the row says it is built, while it is.
  final Map<int, BuildContext> builtRows;

  final T item;
  final int rowIndex;
  final int displayIndex;
  final List<KasuTableColumn<T>> columns;
  final List<double> widths;
  final double height;
  final KasuTableStyle style;
  final void Function(KasuRowEvent<T>)? onTap;
  final void Function(KasuRowEvent<T>)? onSecondaryTap;
  final void Function(KasuRowEvent<T>)? onLongPress;

  @override
  State<_Row<T>> createState() => _RowState<T>();
}

class _RowState<T> extends State<_Row<T>> {
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    widget.builtRows[widget.rowIndex] = context;
  }

  @override
  void dispose() {
    if (identical(widget.builtRows[widget.rowIndex], context)) {
      widget.builtRows.remove(widget.rowIndex);
    }
    super.dispose();
  }

  KasuRowEvent<T> _event(Offset global, Offset local, PointerDeviceKind? kind) {
    String? columnId;
    var x = 0.0;
    for (final (i, c) in widget.columns.indexed) {
      x += widget.widths[i];
      if (local.dx < x) {
        columnId = c.id;
        break;
      }
    }
    return KasuRowEvent<T>(
      item: widget.item,
      rowIndex: widget.rowIndex,
      displayIndex: widget.displayIndex,
      columnId: columnId,
      globalPosition: global,
      localPosition: local,
      kind: kind,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    Widget row = DecoratedBox(
      decoration: BoxDecoration(
        color: _hovered ? w.style.hoverColor : null,
        border: Border(bottom: BorderSide(color: w.style.ruleColor!)),
      ),
      child: SizedBox(
        height: w.height,
        child: Row(
          children: [
            for (final (i, c) in w.columns.indexed)
              SizedBox(
                width: w.widths[i],
                child: Padding(
                  padding: w.style.cellPadding,
                  child: Align(
                    alignment: c.alignment,
                    child: Builder(
                      builder: (context) => c.cell(context, w.item),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (w.onTap != null || w.onSecondaryTap != null || w.onLongPress != null) {
      row = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: w.onTap == null
            ? null
            : (d) =>
                  w.onTap!(_event(d.globalPosition, d.localPosition, d.kind)),
        onSecondaryTapUp: w.onSecondaryTap == null
            ? null
            : (d) => w.onSecondaryTap!(
                _event(d.globalPosition, d.localPosition, d.kind),
              ),
        onLongPressStart: w.onLongPress == null
            ? null
            : (d) => w.onLongPress!(
                // LongPressStartDetails has no pointer kind; a long press
                // is nearly always touch.
                _event(d.globalPosition, d.localPosition, null),
              ),
        child: row,
      );
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: row,
    );
  }
}

/// The handle on a resizable column's end edge in the header: a rule
/// (the [KasuTableStyle.ruleColor]), wider and in the
/// [KasuTableStyle.resizeHandleColor] while hovered, focused or dragged.
/// Dragging it reports the column's [width] as it goes ([onMove]) and when
/// let go ([onDone]); ← and → move it by 16 px (mirrored right to left); a
/// double tap gives the column its own width back ([onReset]).
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    super.key,
    required this.width,
    required this.min,
    required this.max,
    required this.label,
    required this.style,
    required this.onMove,
    required this.onDone,
    required this.onReset,
  });

  /// How wide the handle is, inside the column's end edge.
  static const thickness = 8.0;

  final double width;
  final double min;
  final double max;
  final String label;
  final KasuTableStyle style;
  final ValueChanged<double> onMove;
  final ValueChanged<double> onDone;
  final VoidCallback onReset;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  static const _step = 16.0;
  double? _dragging;
  bool _hover = false;
  bool _focused = false;

  double _clamp(double v) => v.clamp(widget.min, widget.max);

  void _key(bool wider) =>
      widget.onDone(_clamp(widget.width + (wider ? _step : -_step)));

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final active = _hover || _focused || _dragging != null;
    return Semantics(
      label: widget.label,
      value: '${widget.width.round()}',
      increasedValue: '${_clamp(widget.width + _step).round()}',
      decreasedValue: '${_clamp(widget.width - _step).round()}',
      onIncrease: () => _key(true),
      onDecrease: () => _key(false),
      child: Focus(
        onFocusChange: (f) => setState(() => _focused = f),
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          final right = event.logicalKey == LogicalKeyboardKey.arrowRight;
          final left = event.logicalKey == LogicalKeyboardKey.arrowLeft;
          if (!right && !left) return KeyEventResult.ignored;
          // The end edge is on the right, or on the left right to left.
          _key(right != rtl);
          return KeyEventResult.handled;
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) =>
                setState(() => _dragging = widget.width),
            onHorizontalDragUpdate: (d) {
              final next =
                  (_dragging ?? widget.width) +
                  (rtl ? -d.delta.dx : d.delta.dx);
              setState(() => _dragging = next);
              // Drawn within the column's limits by the layout; kept
              // within them when let go.
              widget.onMove(next);
            },
            onHorizontalDragEnd: (_) {
              final v = _dragging;
              setState(() => _dragging = null);
              if (v != null) widget.onDone(_clamp(v));
            },
            onHorizontalDragCancel: () => setState(() => _dragging = null),
            onDoubleTap: widget.onReset,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: active ? 3 : 1,
                margin: const EdgeInsets.symmetric(vertical: 10),
                color: active
                    ? widget.style.resizeHandleColor
                    : widget.style.ruleColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs [onShown] once, right after it first appears.
class _LoadMoreTrigger extends StatefulWidget {
  const _LoadMoreTrigger({required this.onShown, required this.child});

  final Future<void> Function() onShown;
  final Widget child;

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  @override
  void initState() {
    super.initState();
    // Not during the list's build.
    scheduleMicrotask(widget.onShown);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Turns the browser's context menu off while the mouse is over [child]
/// (web only), so a right-click reaches the table. Counts nested and
/// neighbouring tables, so leaving one doesn't turn it back on over
/// another.
class _MenuGuard extends StatefulWidget {
  const _MenuGuard({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  static int _inside = 0;

  @override
  State<_MenuGuard> createState() => _MenuGuardState();
}

class _MenuGuardState extends State<_MenuGuard> {
  bool _in = false;

  void _set(bool inside) {
    if (inside == _in || !kIsWeb) return;
    _in = inside;
    final before = _MenuGuard._inside;
    _MenuGuard._inside += inside ? 1 : -1;
    if (inside && before == 0) {
      unawaited(BrowserContextMenu.disableContextMenu());
    } else if (!inside && _MenuGuard._inside == 0) {
      unawaited(BrowserContextMenu.enableContextMenu());
    }
  }

  @override
  void didUpdateWidget(_MenuGuard old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _set(false);
  }

  @override
  void dispose() {
    _set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return MouseRegion(
      onEnter: (_) => _set(true),
      onExit: (_) => _set(false),
      child: widget.child,
    );
  }
}
