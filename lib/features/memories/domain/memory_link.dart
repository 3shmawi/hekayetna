import 'package:family_stories/features/memories/domain/memory.dart';

/// A memory's address, as a route and as a notification payload: the kind and
/// an id, nothing else. Both are untrusted input.
typedef MemoryLink = ({MemoryKind kind, String id});

final _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

MemoryLink? memoryLink(String? kind, String? id) {
  final parsed = MemoryKind.fromSlug(kind);
  return parsed == null || id == null || !_id.hasMatch(id)
      ? null
      : (kind: parsed, id: id);
}

/// `kind/id` and nothing else.
MemoryLink? parseMemoryPayload(String? payload) {
  final parts = payload?.split('/');
  return parts == null || parts.length != 2
      ? null
      : memoryLink(parts[0], parts[1]);
}

String memoryPayload(Memory memory) => '${memory.kind.slug}/${memory.id}';
