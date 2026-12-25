import 'package:family_stories/features/push/domain/push_message.dart';
import 'package:flutter_test/flutter_test.dart';

const _id = '0f8b2c9a-1111-4222-8333-abcdefabcdef';

void main() {
  test('the two kinds', () {
    final story = PushMessage.parse({'type': 'new_story', 'story_id': _id});
    expect((story?.type, story?.storyId), (PushType.newStory, _id));
    final joined = PushMessage.parse({
      'type': 'member_joined',
      // Nothing else in a payload is read.
      'story_id': '../../account',
      'url': 'https://evil.example.com',
    });
    expect((joined?.type, joined?.storyId), (PushType.memberJoined, null));
  });

  test('hostile payloads are refused', () {
    for (final data in <Map<String, Object?>?>[
      null,
      {},
      {'type': 5},
      {
        'type': ['new_story'],
      },
      {'type': 'delete_account'},
      {'type': 'new_story'},
      {'type': 'new_story', 'story_id': 7},
      {
        'type': 'new_story',
        'story_id': {'id': _id},
      },
      {'type': 'new_story', 'story_id': ''},
      {'type': 'new_story', 'story_id': 'search'},
      {'type': 'new_story', 'story_id': '../../settings/export'},
      {'type': 'new_story', 'story_id': '$_id/../..'},
      {'type': 'new_story', 'story_id': '$_id?from=x'},
      {'type': 'new_story', 'story_id': '$_id\n'},
      {'type': 'new_story', 'story_id': 'https://evil.example.com/$_id'},
      {'type': 'new_story', 'story_id': "' or 1=1 --"},
      {'type': 'new_story', 'story_id': 'a' * 100000},
      {'route': '/account'},
    ]) {
      expect(PushMessage.parse(data), isNull, reason: '$data'.padRight(1));
    }
  });
}
