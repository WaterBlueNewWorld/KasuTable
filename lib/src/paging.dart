import 'package:flutter/foundation.dart';

import 'pager.dart';

/// How a [KasuTable] splits its rows into pages, shown with a [KasuPager]
/// under the rows. Without one (`paging: null`) the table is a single
/// scrolling list, optionally with load-more.
@immutable
sealed class KasuPaging {
  const KasuPaging({
    required this.pageSizeOptions,
    required this.onPageSizeChanged,
    required this.labels,
  });

  /// The choices of the pager's rows-per-page picker.
  final List<int> pageSizeOptions;

  /// Called when the user picks another page size. For
  /// [KasuLocalPaging] the table applies it itself; for
  /// [KasuRemotePaging] the owner must (and fetch again). Null hides the
  /// picker.
  final ValueChanged<int>? onPageSizeChanged;

  /// The pager's words.
  final KasuPagerLabels labels;
}

/// Every row is already in [KasuTable.rows]; the table sorts them all and
/// shows one page at a time. It keeps the page and the page size itself,
/// starting from [initialPage] and [pageSize].
///
/// Sorting goes back to the first page. When the rows change, the page is
/// kept if it still exists, else the last page shows.
class KasuLocalPaging extends KasuPaging {
  /// Creates local paging.
  const KasuLocalPaging({
    this.pageSize = 25,
    this.initialPage = 0,
    this.onPageChanged,
    super.pageSizeOptions = const [10, 25, 50, 100],
    super.onPageSizeChanged,
    this.showPageSizePicker = true,
    super.labels = const KasuPagerLabels(),
  }) : assert(pageSize > 0),
       assert(initialPage >= 0);

  /// Rows per page to start with.
  final int pageSize;

  /// The page to start on, from 0.
  final int initialPage;

  /// Called when the page changes (from 0), for example to keep it in the
  /// URL.
  final ValueChanged<int>? onPageChanged;

  /// Whether the pager offers a rows-per-page picker (the table applies
  /// the choice; [onPageSizeChanged] only reports it).
  final bool showPageSizePicker;
}

/// The owner fetches each page (a server's `startIndex` / `limit`): the
/// table shows [KasuTable.rows] as the page [page], and asks for another
/// one through [onPageChanged].
///
/// The table doesn't sort a page by itself in this mode (a sorted slice
/// would mislead): sortable headers only report through
/// `KasuTable.onSortChanged`, for the server to sort.
class KasuRemotePaging extends KasuPaging {
  /// Creates remote paging.
  const KasuRemotePaging({
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.onPageChanged,
    this.hasNextPage = false,
    this.loading = false,
    super.pageSizeOptions = const [10, 25, 50, 100],
    super.onPageSizeChanged,
    super.labels = const KasuPagerLabels(),
  }) : assert(page >= 0),
       assert(pageSize > 0);

  /// The page [KasuTable.rows] holds, from 0.
  final int page;

  /// Rows per page.
  final int pageSize;

  /// How many rows there are in all (the server's total record count);
  /// null when unknown, then [hasNextPage] enables Next.
  final int? totalCount;

  /// Whether there's a page after this one, when [totalCount] is null.
  final bool hasNextPage;

  /// Fetch and show page n (from 0).
  final ValueChanged<int> onPageChanged;

  /// A page is being fetched: the table shows a thin progress bar over the
  /// rows and disables the pager.
  final bool loading;
}
