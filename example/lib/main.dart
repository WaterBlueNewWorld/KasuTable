// Examples of kasu_table, one per tab:
//
// - Scrolling: every row in one virtualised list, sortable headers, a footer,
//   and a context menu on right-click (mouse) or long-press (touch).
// - Local pages: every row loaded, shown 25 at a time with a pager.
// - Server pages: one page at a time from a (fake) server that sorts.
// - Load more: rows arrive in batches as the list scrolls to the end.

import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kasu_table/kasu_table.dart';

void main() => runApp(const ExampleApp());

/// One row of the table.
typedef Movie = ({
  int id,
  String title,
  int year,
  double? rating,
  DateTime added,
});

/// 500 made-up movies, the same on every run.
final List<Movie> movies = _makeMovies(500);

List<Movie> _makeMovies(int count) {
  final random = Random(7);
  const words = [
    'Silent', 'River', 'Paper', 'Moon', 'Glass', 'Harbor', //
    'Winter', 'Orchard', 'Signal', 'Ember', 'Atlas', 'Lantern',
  ];
  String word() => words[random.nextInt(words.length)];
  return [
    for (var i = 0; i < count; i++)
      (
        id: i + 1,
        title: '${word()} ${word()}',
        year: 1950 + random.nextInt(76),
        // About one in ten has no rating yet: those sort last both ways.
        rating: random.nextInt(10) == 0 ? null : (random.nextInt(91) + 10) / 10,
        added: DateTime(2024).add(Duration(hours: random.nextInt(24 * 700))),
      ),
  ];
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The columns, built once and shared: a new list on every build would
/// re-sort every row.
final List<KasuTableColumn<Movie>> movieColumns = [
  KasuTableColumn(
    id: 'id',
    header: const Text('#'),
    width: 72,
    sortKey: (m) => m.id,
    sorter: const KasuRadixSorter(), // whole numbers: radix sort is fastest
    alignment: AlignmentDirectional.centerEnd,
    cell: (context, m) => Text('${m.id}'),
  ),
  KasuTableColumn(
    id: 'title',
    header: const Text('Title'),
    flex: 2, // twice the share of the other flexible column
    minWidth: 180,
    sortKey: (m) => m.title,
    cell: (context, m) => Text(m.title, overflow: TextOverflow.ellipsis),
  ),
  KasuTableColumn(
    id: 'year',
    header: const Text('Year'),
    width: 96,
    sortKey: (m) => m.year,
    sorter: const KasuRadixSorter(),
    alignment: AlignmentDirectional.centerEnd,
    cell: (context, m) => Text('${m.year}'),
  ),
  KasuTableColumn(
    id: 'rating',
    header: const Text('Rating'),
    width: 104,
    sortKey: (m) => m.rating,
    alignment: AlignmentDirectional.centerEnd,
    cell: (context, m) => Text(m.rating?.toStringAsFixed(1) ?? '—'),
  ),
  KasuTableColumn(
    id: 'added',
    header: const Text('Added'),
    minWidth: 130,
    sortKey: (m) => m.added,
    sorter: const KasuRadixSorter(), // DateTimes work too
    cell: (context, m) => Text(_date(m.added)),
  ),
];

/// The example app: one tab per way of using the table.
class ExampleApp extends StatelessWidget {
  /// Creates the app.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'kasu_table example',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.teal,
      brightness: Brightness.dark,
    ),
    home: const DefaultTabController(length: 4, child: ExampleHome()),
  );
}

/// The tabs.
class ExampleHome extends StatelessWidget {
  /// Creates the tabs.
  const ExampleHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('kasu_table'),
      bottom: const TabBar(
        isScrollable: true,
        tabs: [
          Tab(text: 'Scrolling'),
          Tab(text: 'Local pages'),
          Tab(text: 'Server pages'),
          Tab(text: 'Load more'),
        ],
      ),
    ),
    body: const TabBarView(
      // Swiping between tabs would fight the table's sideways scroll.
      physics: NeverScrollableScrollPhysics(),
      children: [
        ScrollingDemo(),
        LocalPagingDemo(),
        RemotePagingDemo(),
        LoadMoreDemo(),
      ],
    ),
  );
}

void _say(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// A row's context menu: a popup at the pointer for a mouse right-click, a
/// bottom sheet for a touch long-press.
Future<void> showRowMenu(BuildContext context, KasuRowEvent<Movie> e) async {
  final movie = e.item;
  final String? choice;
  if (e.kind == PointerDeviceKind.touch) {
    choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(movie.title), subtitle: Text('${movie.year}')),
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: const Text('Watch'),
              onTap: () => Navigator.pop(context, 'Watch'),
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: const Text('Add to list'),
              onTap: () => Navigator.pop(context, 'Add to list'),
            ),
          ],
        ),
      ),
    );
  } else {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        e.globalPosition & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(value: 'Watch', child: Text('Watch')),
        PopupMenuItem(value: 'Add to list', child: Text('Add to list')),
      ],
    );
  }
  if (choice != null && context.mounted) {
    _say(context, '$choice: ${movie.title}');
  }
}

/// Every row in one scrolling list.
class ScrollingDemo extends StatelessWidget {
  /// Creates the demo.
  const ScrollingDemo({super.key});

  @override
  Widget build(BuildContext context) => KasuTable<Movie>(
    rows: movies,
    columns: movieColumns,
    sorter: const KasuMergeSorter(), // for columns without their own sorter
    initialSort: const KasuTableSort('year', ascending: false),
    footer: Center(child: Text('${movies.length} movies')),
    style: KasuTableStyle(
      headerColor: Theme.of(context).colorScheme.surfaceContainerHigh,
    ),
    onRowTap: (e) =>
        _say(context, '${e.item.title}, row ${e.rowIndex}, ${e.columnId}'),
    onRowSecondaryTap: (e) => showRowMenu(context, e),
    onRowLongPress: (e) => showRowMenu(context, e),
  );
}

/// Every row loaded, shown a page at a time.
class LocalPagingDemo extends StatelessWidget {
  /// Creates the demo.
  const LocalPagingDemo({super.key});

  @override
  Widget build(BuildContext context) => KasuTable<Movie>(
    rows: movies,
    columns: movieColumns,
    paging: const KasuLocalPaging(
      pageSize: 25,
      pageSizeOptions: [10, 25, 50, 100],
    ),
    onRowSecondaryTap: (e) => showRowMenu(context, e),
    onRowLongPress: (e) => showRowMenu(context, e),
  );
}

/// A stand-in for a server API that sorts and pages: `?page=&size=&sort=`.
class FakeMovieServer {
  /// Serves [movies].
  const FakeMovieServer(this.movies);

  /// Every movie the server has.
  final List<Movie> movies;

  /// One page, sorted by [sort], after a network-like delay.
  Future<({List<Movie> items, int total})> fetch({
    required int page,
    required int pageSize,
    KasuTableSort? sort,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    // A real server would sort in its database; sortedIndexes is the
    // table's own sort, handy here.
    final order = sortedIndexes(movies, movieColumns, sort);
    return (
      items: [
        for (final i in order.skip(page * pageSize).take(pageSize)) movies[i],
      ],
      total: movies.length,
    );
  }
}

/// One page at a time from a server, which also sorts.
class RemotePagingDemo extends StatefulWidget {
  /// Creates the demo.
  const RemotePagingDemo({super.key});

  @override
  State<RemotePagingDemo> createState() => _RemotePagingDemoState();
}

class _RemotePagingDemoState extends State<RemotePagingDemo> {
  final _server = FakeMovieServer(movies);
  var _page = 0;
  var _pageSize = 25;
  KasuTableSort? _sort;
  List<Movie> _rows = const [];
  int? _total;
  var _loading = true;
  var _request = 0; // drops answers to requests that were overtaken

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final request = ++_request;
    if (!_loading) setState(() => _loading = true);
    final result = await _server.fetch(
      page: _page,
      pageSize: _pageSize,
      sort: _sort,
    );
    if (!mounted || request != _request) return;
    setState(() {
      _rows = result.items;
      _total = result.total;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) => KasuTable<Movie>(
    rows: _rows,
    columns: movieColumns,
    onSortChanged: (sort) {
      _sort = sort;
      _page = 0;
      _fetch();
    },
    empty: _loading ? null : const Center(child: Text('No movies')),
    paging: KasuRemotePaging(
      page: _page,
      pageSize: _pageSize,
      totalCount: _total,
      loading: _loading,
      onPageChanged: (page) {
        _page = page;
        _fetch();
      },
      onPageSizeChanged: (size) {
        _pageSize = size;
        _page = 0;
        _fetch();
      },
    ),
  );
}

/// Rows arrive 40 at a time as the list reaches its end.
class LoadMoreDemo extends StatefulWidget {
  /// Creates the demo.
  const LoadMoreDemo({super.key});

  @override
  State<LoadMoreDemo> createState() => _LoadMoreDemoState();
}

class _LoadMoreDemoState extends State<LoadMoreDemo> {
  static const _batch = 40;
  List<Movie> _rows = movies.take(_batch).toList();

  bool get _hasMore => _rows.length < movies.length;

  Future<void> _loadMore() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    // A new list, not an added-to one: the table re-sorts when `rows`
    // changes identity.
    setState(
      () => _rows = [..._rows, ...movies.skip(_rows.length).take(_batch)],
    );
  }

  @override
  Widget build(BuildContext context) => KasuTable<Movie>(
    rows: _rows,
    columns: movieColumns,
    onLoadMore: _loadMore,
    hasMore: _hasMore,
    loadMoreBuilder: (context) => const Center(
      child: SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
    footer: _hasMore
        ? null
        : Center(child: Text('All ${movies.length} movies loaded')),
  );
}
