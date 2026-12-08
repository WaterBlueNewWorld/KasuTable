import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The words a [KasuPager] uses. Replace them to translate the pager or to
/// match an app's voice; the defaults are plain English.
@immutable
class KasuPagerLabels {
  /// Creates labels; every one has an English default.
  const KasuPagerLabels({
    this.rowsPerPage = 'Rows per page',
    this.range = _range,
    this.openRange = _openRange,
    this.pageOf = _pageOf,
    this.page = _page,
    this.firstPage = 'First page',
    this.previousPage = 'Previous page',
    this.nextPage = 'Next page',
    this.lastPage = 'Last page',
  });

  /// Next to the page-size picker.
  final String rowsPerPage;

  /// "26–50 of 120": the rows shown ([first] and [last], counted from 1)
  /// and the [total].
  final String Function(int first, int last, int total) range;

  /// "26–50": the rows shown when the total isn't known.
  final String Function(int first, int last) openRange;

  /// "Page 3 of 10" (both counted from 1); [count] is null when the total
  /// isn't known ("Page 3").
  final String Function(int page, int? count) pageOf;

  /// A numbered page button's accessible name: "Page 3".
  final String Function(int page) page;

  /// Tooltip of the first-page button.
  final String firstPage;

  /// Tooltip of the previous-page button.
  final String previousPage;

  /// Tooltip of the next-page button.
  final String nextPage;

  /// Tooltip of the last-page button.
  final String lastPage;

  static String _range(int first, int last, int total) =>
      '$first–$last of $total';
  static String _openRange(int first, int last) => '$first–$last';
  static String _pageOf(int page, int? count) =>
      count == null ? 'Page $page' : 'Page $page of $count';
  static String _page(int page) => 'Page $page';
}

/// Page navigation for a list split into pages: "26–50 of 120", first /
/// previous / numbered pages / next / last, and an optional rows-per-page
/// picker.
///
/// Controlled: it shows [page] and calls [onPageChanged] with the page
/// asked for; the owner rebuilds it with the new page. Pages count from 0
/// in the API and from 1 on screen.
///
/// It adapts to its width, measuring its own text: the richest layout
/// that fits, from everything (rows-per-page, range, first / previous /
/// numbered pages / next / last), then without the first / last arrows
/// (the numbers reach both ends), then without the picker, then "Page 3
/// of 10" instead of the numbers, down to previous / "3 / 10" / next.
///
/// When [totalCount] is null (a server that doesn't say how many there
/// are), [hasNextPage] decides whether Next is enabled, and there is no
/// Last button.
class KasuPager extends StatelessWidget {
  /// Creates a pager.
  const KasuPager({
    super.key,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.onPageChanged,
    this.hasNextPage = false,
    this.pageItemCount,
    this.pageSizeOptions = const [10, 25, 50, 100],
    this.onPageSizeChanged,
    this.enabled = true,
    this.labels = const KasuPagerLabels(),
  }) : assert(page >= 0),
       assert(pageSize > 0);

  /// The page shown, from 0.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// How many rows there are in all; null when unknown.
  final int? totalCount;

  /// Asks for another page (from 0).
  final ValueChanged<int> onPageChanged;

  /// Whether there is a page after this one, when [totalCount] is null.
  final bool hasNextPage;

  /// How many rows this page holds, when [totalCount] is null (the last
  /// page may be short). Defaults to [pageSize].
  final int? pageItemCount;

  /// The choices of the rows-per-page picker.
  final List<int> pageSizeOptions;

  /// Changes the page size; null hides the picker.
  final ValueChanged<int>? onPageSizeChanged;

  /// False disables every control (while a page loads).
  final bool enabled;

  /// The pager's words.
  final KasuPagerLabels labels;

  /// How many pages there are, or null when the total is unknown. At least
  /// 1: an empty list still has its (empty) first page.
  int? get pageCount {
    final total = totalCount;
    if (total == null) return null;
    return math.max(1, (total + pageSize - 1) ~/ pageSize);
  }

  bool get _hasNext {
    final count = pageCount;
    return count == null ? hasNextPage : page < count - 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width.ceilToDouble();
    }

    final count = pageCount;
    final range = _rangeText();
    final pageOf = labels.pageOf(page + 1, count);
    final short = count == null ? '${page + 1}' : '${page + 1} / $count';
    const icon = 48.0;
    final slots = count == null ? const <int?>[] : pagerSlots(page, count);
    final numbersWidth = slots.fold<double>(
      0,
      (w, s) =>
          w + (s == null ? 32 : math.max(36, measure('${s + 1}') + 16) + 4),
    );
    final pickerWidth =
        measure(labels.rowsPerPage) +
        8 +
        pageSizeOptions.fold<double>(0, (w, n) => math.max(w, measure('$n'))) +
        40 +
        24;
    final rangeWidth = measure(range) + 16;
    final edges = count == null ? 0 : 2; // first / last buttons

    // The richest layout that fits, from everything down to "‹ 3 / 10 ›".
    final layouts = <_PagerLayout>[
      if (onPageSizeChanged != null && count != null)
        _PagerLayout(
          picker: true,
          range: true,
          edges: true,
          numbers: true,
          width: pickerWidth + rangeWidth + icon * 4 + numbersWidth,
        ),
      // With numbers showing, the first and last pages have buttons
      // already: the arrows to them go before the picker does.
      if (onPageSizeChanged != null && count != null)
        _PagerLayout(
          picker: true,
          range: true,
          numbers: true,
          width: pickerWidth + rangeWidth + icon * 2 + numbersWidth,
        ),
      if (count != null)
        _PagerLayout(
          range: true,
          edges: true,
          numbers: true,
          width: rangeWidth + icon * 4 + numbersWidth,
        ),
      _PagerLayout(
        range: true,
        edges: true,
        width: rangeWidth + icon * (2 + edges) + measure(pageOf) + 16,
      ),
      _PagerLayout(
        range: true,
        width: rangeWidth + icon * 2 + measure(short) + 16,
      ),
      _PagerLayout(width: icon * 2 + measure(short) + 16),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - 16; // the padding below
        final layout = layouts.firstWhere(
          (l) => l.width <= available,
          orElse: () => layouts.last,
        );
        final Widget middle;
        if (layout.numbers) {
          middle = Row(
            mainAxisSize: MainAxisSize.min,
            children: _numbers(context, slots),
          );
        } else {
          middle = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              layout.edges ? pageOf : short,
              style: textStyle,
              maxLines: 1,
            ),
          );
        }
        final row = Row(
          children: [
            if (layout.picker) ..._pageSizePicker(textStyle),
            if (layout.range)
              Expanded(
                child: Text(
                  range,
                  style: textStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
            else
              const Spacer(),
            if (layout.edges && count != null)
              _iconButton(
                Icons.first_page_rounded,
                labels.firstPage,
                page > 0 ? () => onPageChanged(0) : null,
              ),
            _iconButton(
              Icons.chevron_left_rounded,
              labels.previousPage,
              page > 0 ? () => onPageChanged(page - 1) : null,
            ),
            middle,
            _iconButton(
              Icons.chevron_right_rounded,
              labels.nextPage,
              _hasNext ? () => onPageChanged(page + 1) : null,
            ),
            if (layout.edges && count != null)
              _iconButton(
                Icons.last_page_rounded,
                labels.lastPage,
                page < count - 1 ? () => onPageChanged(count - 1) : null,
              ),
          ],
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          // Even the smallest layout can be too wide in a tiny box: shrink
          // rather than overflow.
          child: layout.width <= available
              ? row
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: SizedBox(width: layout.width, child: row),
                ),
        );
      },
    );
  }

  String _rangeText() {
    final total = totalCount;
    final first = page * pageSize + 1;
    if (total == null) {
      final shown = pageItemCount ?? pageSize;
      return shown == 0
          ? labels.openRange(first - 1, first - 1)
          : labels.openRange(first, first + shown - 1);
    }
    if (total == 0) return labels.range(0, 0, 0);
    final last = math.min(total, (page + 1) * pageSize);
    return labels.range(math.min(first, total), last, total);
  }

  List<Widget> _pageSizePicker(TextStyle? style) => [
    Text(labels.rowsPerPage, style: style),
    const SizedBox(width: 8),
    DropdownButton<int>(
      value: pageSizeOptions.contains(pageSize) ? pageSize : null,
      isDense: true,
      style: style,
      underline: const SizedBox.shrink(),
      items: [
        for (final n in pageSizeOptions)
          DropdownMenuItem(value: n, child: Text('$n')),
      ],
      onChanged: enabled
          ? (n) {
              if (n != null && n != pageSize) onPageSizeChanged!(n);
            }
          : null,
    ),
    const SizedBox(width: 24),
  ];

  Widget _iconButton(IconData icon, String tooltip, VoidCallback? onPressed) =>
      IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: enabled ? onPressed : null,
      );

  List<Widget> _numbers(BuildContext context, List<int?> slots) {
    final scheme = Theme.of(context).colorScheme;
    return [
      for (final slot in slots)
        if (slot == null)
          const SizedBox(width: 32, child: Center(child: Text('…')))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Semantics(
              selected: slot == page,
              label: labels.page(slot + 1),
              excludeSemantics: true,
              button: true,
              child: SizedBox(
                height: 36,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(36, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: const StadiumBorder(),
                    foregroundColor: scheme.onSurfaceVariant,
                    // The current page can't be pressed; the disabled
                    // colours keep it highlighted and readable.
                    disabledBackgroundColor: slot == page
                        ? scheme.primary
                        : null,
                    disabledForegroundColor: slot == page
                        ? scheme.onPrimary
                        : scheme.onSurface.withValues(alpha: 0.38),
                  ),
                  onPressed: enabled && slot != page
                      ? () => onPageChanged(slot)
                      : null,
                  child: Text('${slot + 1}'),
                ),
              ),
            ),
          ),
    ];
  }
}

/// Which page buttons a pager shows for [page] of [count] pages (pages
/// from 0): the first and last always, the current page with its
/// neighbours, and null for a "…" gap. Always exactly [maxSlots] entries
/// (odd, at least 7) once there are more pages than that; a gap never hides
/// a single page.
List<int?> pagerSlots(int page, int count, {int maxSlots = 7}) {
  assert(maxSlots >= 7 && maxSlots.isOdd);
  if (count <= maxSlots) return [for (var i = 0; i < count; i++) i];
  // Near the start: 1 2 3 4 5 … 10
  if (page < maxSlots - 3) {
    return [for (var i = 0; i <= maxSlots - 3; i++) i, null, count - 1];
  }
  // Near the end: 1 … 6 7 8 9 10
  if (page > count - (maxSlots - 2)) {
    return [0, null, for (var i = count - (maxSlots - 2); i < count; i++) i];
  }
  // In the middle: 1 … 4 5 6 … 10
  final inner = maxSlots - 4;
  final start = page - (inner - 1) ~/ 2;
  return [
    0,
    null,
    for (var i = start; i < start + inner; i++) i,
    null,
    count - 1,
  ];
}

/// One way of laying out a [KasuPager], and the width it needs.
class _PagerLayout {
  const _PagerLayout({
    this.picker = false,
    this.range = false,
    this.edges = false,
    this.numbers = false,
    required this.width,
  });

  final bool picker;
  final bool range;
  final bool edges;
  final bool numbers;
  final double width;
}
