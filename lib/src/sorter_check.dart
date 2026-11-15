import 'dart:math' as math;

import 'sorter.dart';

/// Checks that [sorter] keeps the [KasuSorter] contract, and returns what
/// it got wrong (empty when nothing). Meant for your tests:
///
/// ```dart
/// import 'package:kasu_table/testing.dart';
///
/// test('my sorter', () => expect(checkSorter(const MySorter()), isEmpty));
/// ```
///
/// It sorts a set of samples both ways (empty, one key, all equal, already
/// sorted, reversed, many duplicates, negatives, large and spread-out
/// numbers, strings, dates, and a few thousand random numbers) plus your
/// own [samples], and for each checks that the answer is a permutation, in
/// order, and stable. Samples the sorter declines ([KasuSorter.canSort])
/// are skipped, unless [mustSort] says the sorter should take them.
/// Random samples come from [seed], so a failure repeats.
List<String> checkSorter(
  KasuSorter sorter, {
  Map<String, List<Comparable<Object>>> samples = const {},
  bool Function(String sample)? mustSort,
  int seed = 1923,
}) {
  final random = math.Random(seed);
  final all = <String, List<Comparable<Object>>>{
    'empty': const [],
    'one key': const [7],
    'all equal': List<Comparable<Object>>.filled(9, 4),
    'sorted': [for (var i = 0; i < 50; i++) i],
    'reversed': [for (var i = 50; i > 0; i--) i],
    'duplicates': [for (var i = 0; i < 200; i++) random.nextInt(5)],
    'negatives': [for (var i = 0; i < 200; i++) random.nextInt(2001) - 1000],
    'large numbers': [
      for (var i = 0; i < 100; i++) random.nextInt(1 << 31) * 1000003,
    ],
    'strings': [
      for (var i = 0; i < 100; i++)
        String.fromCharCodes([
          for (var j = 0; j < 1 + random.nextInt(4); j++)
            97 + random.nextInt(4),
        ]),
    ],
    'dates': [
      for (var i = 0; i < 100; i++)
        DateTime.utc(2000).add(Duration(hours: random.nextInt(400000))),
    ],
    'random (5,000)': [
      for (var i = 0; i < 5000; i++) random.nextInt(100000) - 50000,
    ],
    ...samples,
  };
  final problems = <String>[];
  for (final MapEntry(key: label, value: keys) in all.entries) {
    if (keys.isNotEmpty && !sorter.canSort(keys)) {
      if (mustSort?.call(label) ?? false) {
        problems.add('$label: declined (canSort false)');
      }
      continue;
    }
    for (final ascending in [true, false]) {
      final where = '$label, ${ascending ? 'ascending' : 'descending'}';
      final List<int> order;
      try {
        order = sorter.sort(keys, ascending: ascending);
      } catch (e) {
        problems.add('$where: threw $e');
        continue;
      }
      final bad = permutationProblem(order, keys.length);
      if (bad != null) {
        problems.add('$where: not a permutation ($bad)');
        continue;
      }
      for (var p = 1; p < order.length; p++) {
        final a = order[p - 1], b = order[p];
        final c = keys[a].compareTo(keys[b]);
        if (ascending ? c > 0 : c < 0) {
          problems.add(
            '$where: out of order at position $p '
            '(${keys[a]} before ${keys[b]})',
          );
          break;
        }
        if (c == 0 && a > b) {
          problems.add(
            '$where: not stable at position $p '
            '(equal keys ${keys[a]}: index $a before $b)',
          );
          break;
        }
      }
    }
  }
  return problems;
}
