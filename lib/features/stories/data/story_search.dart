import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// Longest query the search field accepts; anything longer is cut.
const int kSearchQueryMaxLength = 100;

// Arabic marks that never change which word it is: the harakat
// (U+064B..U+065F, U+0670) and the tatweel stretch (U+0640).
final RegExp _arabicMarks = RegExp(r'[\u064B-\u065F\u0670\u0640]');

// Invisible direction and joiner marks (zero-width, LRM/RLM, embeddings,
// isolates, BOM) that a keyboard or a paste can slip in.
final RegExp _invisible = RegExp(
  r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
);

final RegExp _alefs = RegExp(r'[\u0623\u0625\u0622]');
final RegExp _spaces = RegExp(r'\s+');

/// Lower-cases, trims and folds [input] so Arabic spellings compare equal:
/// no tashkeel or tatweel; أ إ آ → ا, ى → ي, ة → ه. "اسماء" finds "أسماء".
/// Returns an empty string when nothing searchable is left.
String normalizeForSearch(String input) {
  final folded = input
      .replaceAll(_invisible, '')
      .replaceAll(_arabicMarks, '')
      .replaceAll(_alefs, '\u0627')
      .replaceAll('\u0649', '\u064A')
      .replaceAll('\u0629', '\u0647')
      .toLowerCase();
  return folded.replaceAll(_spaces, ' ').trim();
}

/// [query] as it is shown and kept: cut, without invisible marks, one space
/// between words.
String tidyQuery(String query) =>
    _cut(query).replaceAll(_invisible, '').replaceAll(_spaces, ' ').trim();

String _cut(String query) => query.length > kSearchQueryMaxLength
    ? query.substring(0, kSearchQueryMaxLength)
    : query;

/// The people whose name contains [query], by name. Same normalisation and
/// limits as [searchStories].
List<Person> searchPeople(List<Person> persons, String query) {
  final needle = normalizeForSearch(_cut(query));
  if (needle.isEmpty) return const [];
  return [
    for (final p in persons)
      if (normalizeForSearch(p.fullName).contains(needle)) p,
  ]..sort((a, b) => a.fullName.compareTo(b.fullName));
}

/// Finds the stories that match [query] among [stories] (the ones the
/// member can already see). Pure and plain-text: the query is never used
/// as a pattern, so it cannot throw or match everything.
///
/// A story matches when the query is inside its title, description, a
/// narrator's or a mentioned person's name ([names] maps person id to
/// name) or its topic label ([topicLabel], localized; defaults to the topic
/// key). Title matches come first, then the rest; newest first inside each
/// group. An empty or whitespace-only query matches nothing.
List<Story> searchStories(
  List<Story> stories,
  String query, {
  Map<String, String> names = const {},
  String Function(String topic)? topicLabel,
}) {
  final needle = normalizeForSearch(_cut(query));
  if (needle.isEmpty) return const [];

  bool has(String? text) =>
      text != null && normalizeForSearch(text).contains(needle);

  // Names and topics repeat across stories: each is matched once, so a
  // large family's list stays fast.
  final matchingIds = {
    for (final MapEntry(:key, :value) in names.entries)
      if (has(value)) key,
  };
  final topics = <String, bool>{};
  bool topicMatches(String topic) =>
      topics[topic] ??= has(topicLabel?.call(topic) ?? topic);

  final inTitle = <Story>[];
  final elsewhere = <Story>[];
  for (final story in stories) {
    if (has(story.title)) {
      inTitle.add(story);
      continue;
    }
    final topic = story.topic;
    final matches =
        has(story.description) ||
        story.narratorIds.any(matchingIds.contains) ||
        story.peopleIds.any(matchingIds.contains) ||
        (topic != null && topicMatches(topic));
    if (matches) elsewhere.add(story);
  }
  int newestFirst(Story a, Story b) => b.createdAt.compareTo(a.createdAt);
  return [...inTitle..sort(newestFirst), ...elsewhere..sort(newestFirst)];
}

/// Properties of the stories_searched analytics event: lengths and counts
/// only. The query text is personal data and is never sent.
Map<String, Object> searchEventProperties({
  required int resultCount,
  required int queryLength,
}) => {'result_count': resultCount, 'query_length': queryLength};
