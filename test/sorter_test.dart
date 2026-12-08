import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasu_table/kasu_table.dart';
import 'package:kasu_table/testing.dart';

import 'kasu_table_test.dart' show Bun, buns, columns, order, pump;

/// The samples radix sort should take (whole numbers and dates).
bool radixMustSort(String sample) => const {
  'one key',
  'all equal',
  'sorted',
  'reversed',
  'duplicates',
  'negatives',
  'large numbers',
  'dates',
  'random (5,000)',
}.contains(sample);

/// The README's example: an insertion sort written against the interface.
class InsertionSorter extends KasuSorter {
  const InsertionSorter();

  @override
  String get name => 'insertion';

  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final order = <int>[];
    for (var i = 0; i < keys.length; i++) {
      var at = order.length;
      while (at > 0) {
        final c = keys[order[at - 1]].compareTo(keys[i]);
        if (ascending ? c <= 0 : c >= 0) break;
        at--;
      }
      order.insert(at, i);
    }
    return order;
  }
}

/// Sorts up, and "down" by reversing: wrong for ties.
class ReversingSorter extends KasuSorter {
  const ReversingSorter();
  @override
  String get name => 'reversing';
  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    final up = KasuSorter.standard.sort(keys, ascending: true);
    return ascending ? up : up.reversed.toList();
  }
}

/// Loses the last row.
class DroppingSorter extends KasuSorter {
  const DroppingSorter();
  @override
  String get name => 'dropping';
  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) =>
      KasuSorter.standard.sort(keys, ascending: ascending)..removeLast();
}

/// Doesn't sort at all.
class LazySorter extends KasuSorter {
  const LazySorter();
  @override
  String get name => 'lazy';
  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) =>
      List.generate(keys.length, (i) => i);
}

/// Records what it was given, then sorts like the standard one.
class SpySorter extends KasuSorter {
  SpySorter(this.label);
  final String label;
  final calls = <List<Comparable<Object>>>[];
  @override
  String get name => 'spy $label';
  @override
  List<int> sort(List<Comparable<Object>> keys, {required bool ascending}) {
    calls.add(List.of(keys));
    return KasuSorter.standard.sort(keys, ascending: ascending);
  }
}

/// A key type of our own, radix-sortable through toInt.
class Grade implements Comparable<Grade> {
  const Grade(this.points);
  final int points;
  @override
  int compareTo(Grade other) => points.compareTo(other.points);
  @override
  String toString() => 'Grade($points)';
}

void main() {
  group('the built-in sorters keep the contract', () {
    test('standard', () => expect(checkSorter(KasuSorter.standard), isEmpty));
    test('merge', () => expect(checkSorter(const KasuMergeSorter()), isEmpty));
    test('radix (and takes every number and date sample)', () {
      expect(
        checkSorter(const KasuRadixSorter(), mustSort: radixMustSort),
        isEmpty,
      );
    });
    test('the README\'s insertion sort', () {
      expect(checkSorter(const InsertionSorter()), isEmpty);
    });
  });

  group('checkSorter catches broken sorters', () {
    test('reversing for "down" is not stable', () {
      expect(
        checkSorter(const ReversingSorter()),
        contains(startsWith('duplicates, descending: not stable')),
      );
    });
    test('a missing row', () {
      expect(
        checkSorter(const DroppingSorter()),
        contains(
          'one key, ascending: not a permutation (0 indexes for 1 keys)',
        ),
      );
    });
    test('no sorting at all', () {
      expect(
        checkSorter(const LazySorter()),
        contains(startsWith('reversed, ascending: out of order')),
      );
    });
    test('declining what it should take', () {
      expect(
        checkSorter(const KasuRadixSorter(), mustSort: (s) => s == 'strings'),
        ['strings: declined (canSort false)'],
      );
    });
    test('your own samples run too', () {
      expect(
        checkSorter(
          const LazySorter(),
          samples: {
            'mine': const [3, 1, 2],
          },
        ).where((p) => p.startsWith('mine')),
        isNotEmpty,
      );
    });
  });

  group('KasuRadixSorter', () {
    const radix = KasuRadixSorter();

    test('declines strings, mixed keys and spreads too wide for the web', () {
      expect(radix.canSort(const ['a', 'b']), isFalse);
      expect(radix.canSort(const [1, 'b']), isFalse);
      expect(radix.canSort(const [0, 9007199254740992]), isFalse);
      expect(
        radix.canSort(const [-4503599627370496, 4503599627370495]),
        isTrue,
      );
    });

    test('sorts negatives, dates and durations', () {
      expect(radix.sort(const [3, -7, 0, -7, 12], ascending: true), [
        1, 3, 2, 0, 4, //
      ]);
      expect(radix.sort(const [3, -7, 0, -7, 12], ascending: false), [
        4, 0, 2, 1, 3, //
      ]);
      final dates = [DateTime(2026, 11, 10), DateTime(1999), DateTime(2026)];
      expect(radix.sort(dates, ascending: true), [1, 2, 0]);
      const durations = [Duration(hours: 2), Duration(seconds: 3)];
      expect(radix.sort(durations, ascending: true), [1, 0]);
    });

    test('more digits than one pass (spreads past 65,536 and 2^32)', () {
      final random = math.Random(7);
      final keys = <Comparable<Object>>[
        for (var i = 0; i < 3000; i++)
          random.nextInt(1 << 30) * (1 << 20) - (1 << 49),
      ];
      expect(
        radix.sort(keys, ascending: true),
        KasuSorter.standard.sort(keys, ascending: true),
      );
    });

    test('your own key types through toInt', () {
      final graded = KasuRadixSorter(
        toInt: (k) => k is Grade ? k.points : null,
      );
      const keys = [Grade(80), Grade(65), Grade(80), Grade(99)];
      expect(graded.canSort(keys), isTrue);
      expect(graded.sort(keys, ascending: false), [3, 0, 2, 1]);
      expect(
        checkSorter(
          graded,
          samples: {
            'grades': [for (var i = 0; i < 300; i++) Grade((i * 37) % 101)],
          },
          mustSort: (s) => s == 'grades',
        ),
        isEmpty,
      );
    });
  });

  group('in sortedIndexes', () {
    test('the sorter never sees null keys; they go last both ways', () {
      final spy = SpySorter('table');
      final up = sortedIndexes(
        buns,
        columns,
        const KasuTableSort('rise'),
        sorter: spy,
      );
      expect(spy.calls.single, [30, 10, 10]);
      expect(up, [2, 3, 0, 1]);
      final down = sortedIndexes(
        buns,
        columns,
        const KasuTableSort('rise', ascending: false),
        sorter: spy,
      );
      expect(down, [0, 2, 3, 1]);
    });

    test('a column\'s sorter wins over the table\'s', () {
      final table = SpySorter('table');
      final column = SpySorter('column');
      final cols = [
        for (final c in columns)
          c.id == 'rise'
              ? KasuTableColumn<Bun>(
                  id: c.id,
                  header: c.header,
                  cell: c.cell,
                  width: c.width,
                  sortKey: c.sortKey,
                  sorter: column,
                )
              : c,
      ];
      sortedIndexes(buns, cols, const KasuTableSort('rise'), sorter: table);
      sortedIndexes(buns, cols, const KasuTableSort('name'), sorter: table);
      expect(column.calls, hasLength(1));
      expect(table.calls.single, [
        'melon pan',
        'koppepan',
        'anpan',
        'curry pan',
      ]);
    });

    test('a sorter that declines falls back to the standard sort', () {
      // Radix on names: declined, still sorted.
      expect(
        sortedIndexes(
          buns,
          columns,
          const KasuTableSort('name'),
          sorter: const KasuRadixSorter(),
        ),
        [2, 3, 1, 0],
      );
    });

    test('a broken answer fails an assertion (debug builds) naming it', () {
      expect(
        () => sortedIndexes(
          buns,
          columns,
          const KasuTableSort('name'),
          sorter: const DroppingSorter(),
        ),
        throwsA(
          isA<AssertionError>().having(
            (e) => '${e.message}',
            'message',
            contains('KasuSorter(dropping)'),
          ),
        ),
      );
    });
  });

  testWidgets('a table sorts with its sorter; sortLocally false skips it', (
    tester,
  ) async {
    final spy = SpySorter('table');
    await pump(
      tester,
      KasuTable<Bun>(rows: buns, columns: columns, sorter: spy),
    );
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(order(tester), ['anpan', 'curry pan', 'koppepan', 'melon pan']);
    expect(spy.calls, hasLength(1));

    final server = SpySorter('server');
    await pump(
      tester,
      KasuTable<Bun>(
        key: const ValueKey('server'),
        rows: buns,
        columns: columns,
        sorter: server,
        sortLocally: false,
      ),
    );
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(server.calls, isEmpty);
  });
}
