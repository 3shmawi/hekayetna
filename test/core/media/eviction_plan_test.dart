import 'package:family_stories/core/media/eviction_plan.dart';
import 'package:flutter_test/flutter_test.dart';

CachedFile f(
  String id, {
  int bytes = 10,
  int createdAt = 0,
  int? played,
  bool own = false,
}) => CachedFile(
  id: id,
  bytes: bytes,
  createdAt: createdAt,
  lastPlayedAt: played,
  own: own,
);

void main() {
  test('nothing goes while everything fits, exactly at the limit too', () {
    final plan = planEviction(
      files: [f('a'), f('b')],
      kept: {},
      limitBytes: 20,
    );

    expect(plan.delete, isEmpty);
    expect(plan.protectedOverLimit, isFalse);
  });

  test('least recently played first, never played by age', () {
    final plan = planEviction(
      files: [
        f('new', createdAt: 9),
        f('old', createdAt: 1),
        f('played', played: 5),
      ],
      kept: {},
      limitBytes: 10,
    );

    expect(plan.delete, ['old', 'played']);
  });

  test('own and kept files never go and are reported when too big', () {
    final plan = planEviction(
      files: [f('mine', own: true), f('pinned'), f('other')],
      kept: {'pinned'},
      limitBytes: 5,
    );

    expect(plan.delete, ['other']);
    expect(plan.protectedOverLimit, isTrue);
  });
}
