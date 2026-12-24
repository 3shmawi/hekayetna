import 'package:family_stories/core/sync/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('planPull', () {
    test('fetches new and changed rows, drops missing ones', () {
      final plan = planPull(
        local: {'same': '1', 'changed': '1', 'gone': '1'},
        manifest: {'same': '1', 'changed': '2', 'new': '1'},
      );

      expect(plan.fetch, unorderedEquals(['changed', 'new']));
      expect(plan.gone, {'gone'});
    });

    test('an older server stamp still counts as a change', () {
      final plan = planPull(local: {'a': '9'}, manifest: {'a': '1'});

      expect(plan.fetch, ['a']);
    });

    test('an empty manifest removes everything', () {
      final plan = planPull(local: {'a': '1', 'b': ''}, manifest: {});

      expect(plan.fetch, isEmpty);
      expect(plan.gone, {'a', 'b'});
    });
  });

  group('batches', () {
    for (final (count, sizes) in [
      (0, <int>[]),
      (1, [1]),
      (100, [100]),
      (101, [100, 1]),
    ]) {
      test('splits $count items into $sizes', () {
        final items = List.generate(count, (i) => i);

        final split = batches(items);

        expect([for (final b in split) b.length], sizes);
        expect(split.expand((b) => b), items);
      });
    }
  });

  group('retryDelay', () {
    test('follows the backoff steps and stays at the last one', () {
      expect(
        [for (var i = 1; i <= 7; i++) retryDelay(i).inSeconds],
        [2, 10, 60, 300, 900, 900, 900],
      );
    });

    test('clamps attempts below the first step', () {
      expect(retryDelay(0), const Duration(seconds: 2));
      expect(retryDelay(-3), const Duration(seconds: 2));
    });
  });
}
