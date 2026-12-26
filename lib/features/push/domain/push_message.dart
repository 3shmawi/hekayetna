/// What a push says (spec 17): a kind and, for a story, its id. It comes from
/// outside the app, so anything else is refused.
library;

import 'package:flutter/foundation.dart';

enum PushType {
  newStory('new_story'),
  memberJoined('member_joined');

  const PushType(this.slug);
  final String slug;
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

@immutable
class PushMessage {
  const PushMessage._(this.type, this.storyId);

  final PushType type;

  /// Set for [PushType.newStory] only.
  final String? storyId;

  /// Null for anything that isn't exactly one of ours. Nothing in a payload
  /// is ever used as a path or a link: routes are built from the kind and a
  /// checked id.
  static PushMessage? parse(Map<String, Object?>? data) {
    final type = PushType.values
        .where((t) => t.slug == data?['type'])
        .firstOrNull;
    if (type == null) return null;
    if (type == PushType.memberJoined) return PushMessage._(type, null);
    final id = data?['story_id'];
    if (id is! String || id.length != 36 || !_uuid.hasMatch(id)) return null;
    return PushMessage._(type, id);
  }

  @override
  bool operator ==(Object other) =>
      other is PushMessage && other.type == type && other.storyId == storyId;

  @override
  int get hashCode => Object.hash(type, storyId);
}
