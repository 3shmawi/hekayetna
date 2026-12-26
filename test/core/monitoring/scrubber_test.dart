import 'package:family_stories/core/monitoring/scrubber.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Hostile inputs and the pieces of them that must never survive.
  const cases = <String, List<String>>{
    // One URL.
    // ignore: missing_whitespace_between_adjacent_strings
    'GET https://abc.supabase.co/storage/v1/object/sign/story-audio'
        '/f1/s.m4a?token='
        'eyJhbGciOi.eyJzdWIiOi.sig_123 failed': [
      'abc.supabase',
      'token=',
      'eyJ',
      's.m4a',
      'story-audio',
    ],
    'familystories://join/7K4QM9B': ['7K4QM9B', 'join/'],
    'jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.abcDEF123': ['eyJ'],
    'no user sara.ali@example.com found': ['sara', 'example.com'],
    'row 3f2b8c1e-9a4d-4e2b-8f1a-0c9d8e7f6a5b missing': ['3f2b8c1e', '8f1a'],
    'invite code 7K4-QM9 is wrong': ['7K4', 'QM9'],
    'invite ABCDEFG was used': ['ABCDEFG'],
    'cannot open /data/user/0/com.x/files/drafts/grandma.m4a': [
      'grandma',
      '/data/',
    ],
    r'cannot open C:\Users\Sara\story.zip': ['Sara', 'story.zip'],
    'file nana_1975.m4a is empty': ['nana_1975'],
    'story "How Grandpa left Alexandria" not found': ['Grandpa', 'Alexandria'],
    "title 'Our wedding' is too long": ['wedding'],
    'name “Sara” and «Omar»': ['Sara', 'Omar'],
    'bad value "Sara never closes': ['Sara'],
    'القصة قصة جدي في الإسكندرية غير موجودة': ['جدي', 'الإسكندرية', 'القصة'],
    'person سارة علي not found': ['سارة', 'علي'],
    'story «حكاية ستّي» failed': ['حكاية', 'ستّي'],
    // Made up, and written in two pieces for the secret scanner.
    'apikey: '
        'sb_publishable_abc123DEF456': [
      'sb_publishable',
    ],
    'Authorization: Bearer abc.def.ghi': ['abc.def'],
    'key AKIAIOSFODNN7EXAMPLE1234567890abcdef': ['AKIA'],
  };

  for (final MapEntry(key: input, value: forbidden) in cases.entries) {
    test('scrubs: $input', () {
      final out = Scrubber.scrub(input);
      for (final piece in forbidden) {
        expect(out, isNot(contains(piece)), reason: out);
      }
    });
  }

  test('keeps the words that say what broke', () {
    expect(Scrubber.scrub('upload failed with 500'), 'upload failed with 500');
    expect(Scrubber.scrub("can't join the parts"), "can't join the parts");
  });

  test('huge input is cut, not hung', () {
    final out = Scrubber.scrub('${'a/' * 200000}"');
    expect(out.length, lessThanOrEqualTo(Scrubber.maxLength + 10));
  });

  test('empty and odd input', () {
    expect(Scrubber.scrub(''), '');
    expect(Scrubber.scrub('\u0000\u202e'), '\u0000\u202e');
  });
}
