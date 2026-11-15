/// A sorting algorithm for a [KasuTable]'s columns, when the table sorts
/// its rows itself (not with `sortLocally: false` or remote paging, where a
/// server sorts).
///
/// Implement it to bring your own algorithm (radix, Timsort, a sort tuned
/// for your keys…) and pass it as `KasuTable.sorter` (every column) or
/// `KasuTableColumn.sorter` (one column). The table does the parts every
/// sorter would repeat, so an implementation only orders keys:
///
/// - Rows whose `sortKey` is null never reach the sorter: the table puts
///   them last, in their original order, in both directions.
/// - [sort] gets the other rows' keys, in the rows' own order, and returns
///   their display order as indexes into `keys`.
///
/// **The contract**, checked by `checkSorter` in
/// `package:kasu_table/testing.dart`:
///
/// 1. Return a permutation of `0 … keys.length - 1` (every index once).
/// 2. In order: ascending by `compareTo` when [ascending], else descending.
/// 3. Stable in both directions: equal keys keep increasing index order
///    (so sorting down is not just sorting up reversed).
///
/// A sorter that only handles some keys (radix sort needs whole numbers)
/// says so in [canSort]; the table then uses [KasuSorter.standard].
///
/// ```dart
/// class InsertionSorter extends KasuSorter {
///   const InsertionSorter();
///
///   @override
///   String get name => 'insertion';
///
///   @override
///   List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
///     final order = <int>[];
///     for (var i = 0; i < keys.length; i++) {
///       var at = order.length;
///       // Step left past strictly greater (or smaller, descending) keys:
///       // equal keys stay in index order.
///       while (at > 0) {
///         final c = keys[order[at - 1]].compareTo(keys[i]);
///         if (ascending ? c <= 0 : c >= 0) break;
///         at--;
///       }
///       order.insert(at, i);
///     }
///     return order;
///   }
/// }
/// ```
abstract class KasuSorter {
  /// Lets subclasses be const.
  const KasuSorter();

  /// The table's default: Dart's own `List.sort` on the indexes, with the
  /// original position breaking ties (Dart's sort isn't stable by itself).
  static const KasuSorter standard = _StandardSorter();

  /// A short name, for debugging and error messages ("radix").
  String get name;

  /// Whether this sorter can order [keys] (never null, never empty). False
  /// makes the table use [standard] instead. Default: true.
  bool canSort(List<Comparable<Object>> keys) => true;

  /// The display order of [keys]: indexes into [keys], following the
  /// contract in the class comment.
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending});

  @override
  String toString() => 'KasuSorter($name)';
}

/// [KasuSorter.standard].
class _StandardSorter extends KasuSorter {
  const _StandardSorter();

  @override
  String get name => 'standard';

  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final order = List<int>.generate(keys.length, (i) => i);
    order.sort((a, b) {
      final r = keys[a].compareTo(keys[b]);
      if (r != 0) return ascending ? r : -r;
      return a.compareTo(b);
    });
    return order;
  }
}

/// A stable bottom-up merge sort: O(n log n) comparisons in every case and
/// stable by construction (no tie-breaking needed). Uses one extra list of
/// n indexes.
class KasuMergeSorter extends KasuSorter {
  /// Creates the sorter.
  const KasuMergeSorter();

  @override
  String get name => 'merge';

  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final n = keys.length;
    var from = List<int>.generate(n, (i) => i);
    var to = List<int>.filled(n, 0);
    // "a goes before or with b": keeps the left run's element on ties.
    bool inOrder(int a, int b) {
      final c = keys[a].compareTo(keys[b]);
      return ascending ? c <= 0 : c >= 0;
    }

    for (var width = 1; width < n; width *= 2) {
      for (var lo = 0; lo < n; lo += 2 * width) {
        final mid = lo + width < n ? lo + width : n;
        final hi = lo + 2 * width < n ? lo + 2 * width : n;
        var i = lo, j = mid, k = lo;
        while (i < mid && j < hi) {
          to[k++] = inOrder(from[i], from[j]) ? from[i++] : from[j++];
        }
        while (i < mid) {
          to[k++] = from[i++];
        }
        while (j < hi) {
          to[k++] = from[j++];
        }
      }
      final swap = from;
      from = to;
      to = swap;
    }
    return from;
  }
}

/// An LSD radix sort for whole-number keys: `int`, `DateTime` (by
/// microseconds) and `Duration` (by microseconds), negatives included. O(n
/// × digits), no comparisons; stable. Worth it on large tables of
/// numbers, dates or durations.
///
/// It declines ([canSort] false) any other key, or values too far apart
/// to stay exact on the web, where integers are JavaScript numbers (the
/// table then uses [KasuSorter.standard]). Digits are base 65,536 and
/// computed with division, not bit operations, which JavaScript would cut
/// to 32 bits.
///
/// [toInt] maps your own key types to whole numbers (return null for keys
/// it doesn't know).
class KasuRadixSorter extends KasuSorter {
  /// Creates the sorter. [toInt] adds key types beyond int / DateTime /
  /// Duration.
  const KasuRadixSorter({this.toInt});

  /// Maps other key types to whole numbers, or null when it can't.
  final int? Function(Object key)? toInt;

  /// Largest spread of values sorted exactly everywhere (2^53, the largest
  /// whole number a JavaScript number holds exactly).
  static const _maxSpread = 9007199254740992;

  static const _base = 65536;

  @override
  String get name => 'radix';

  int? _asInt(Object key) => switch (key) {
    final int i => i,
    final DateTime d => d.microsecondsSinceEpoch,
    final Duration d => d.inMicroseconds,
    _ => toInt?.call(key),
  };

  @override
  bool canSort(List<Comparable<Object>> keys) {
    int? min, max;
    for (final k in keys) {
      final v = _asInt(k);
      if (v == null) return false;
      if (min == null || v < min) min = v;
      if (max == null || v > max) max = v;
    }
    return min == null || (max! - min) < _maxSpread;
  }

  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final n = keys.length;
    if (n < 2) return List<int>.generate(n, (i) => i);
    final values = [for (final k in keys) _asInt(k)!];
    var min = values[0], max = values[0];
    for (final v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    // Shift to 0 … spread. Descending sorts (max - v) up, which keeps ties
    // in index order (reversing an ascending result wouldn't).
    final shifted = [for (final v in values) ascending ? v - min : max - v];
    final spread = max - min;
    var order = List<int>.generate(n, (i) => i);
    var next = List<int>.filled(n, 0);
    final counts = List<int>.filled(_base + 1, 0);
    // One stable counting pass per base-65536 digit, least significant
    // first.
    for (var place = 1; place <= spread; place *= _base) {
      counts.fillRange(0, counts.length, 0);
      for (final i in order) {
        counts[(shifted[i] ~/ place) % _base + 1]++;
      }
      for (var d = 1; d <= _base; d++) {
        counts[d] += counts[d - 1];
      }
      for (final i in order) {
        next[counts[(shifted[i] ~/ place) % _base]++] = i;
      }
      final swap = order;
      order = next;
      next = swap;
      // The next place would pass the spread: no more digits.
      if (place > spread ~/ _base) break;
    }
    return order;
  }
}

/// Orders [keys] with [sorter], making sure the answer is usable: when the
/// sorter declines the keys, or (in release builds) returns something that
/// isn't a permutation, [KasuSorter.standard] sorts instead. In debug
/// builds a broken answer fails an assertion naming the sorter.
List<int> orderWith(
  KasuSorter sorter,
  List<Comparable<Object>> keys, {
  required bool ascending,
}) {
  if (keys.length < 2 || identical(sorter, KasuSorter.standard)) {
    return KasuSorter.standard.sort(keys, ascending: ascending);
  }
  if (!sorter.canSort(keys)) {
    return KasuSorter.standard.sort(keys, ascending: ascending);
  }
  final order = sorter.sort(keys, ascending: ascending);
  final problem = permutationProblem(order, keys.length);
  if (problem == null) return order;
  assert(false, '$sorter returned a bad order: $problem');
  return KasuSorter.standard.sort(keys, ascending: ascending);
}

/// Why [order] isn't a permutation of `0 … length - 1`, or null if it is.
/// Internal: used by the table and by `checkSorter`.
String? permutationProblem(List<int> order, int length) {
  if (order.length != length) {
    return '${order.length} indexes for $length keys';
  }
  final seen = List<bool>.filled(length, false);
  for (final i in order) {
    if (i < 0 || i >= length) return 'index $i out of range';
    if (seen[i]) return 'index $i twice';
    seen[i] = true;
  }
  return null;
}
