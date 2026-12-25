import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_form_validation.dart';

/// Newest first.
List<Story> elderStories(List<Story> all) =>
    [...all]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

/// Someone else's story this phone has not heard to the end yet: not one the
/// signed-in member saved, nor one in the elder's own voice.
bool isNewForElder(
  Story story, {
  required Set<String> heard,
  required String? userId,
  required String? elderPersonId,
}) =>
    !heard.contains(story.id) &&
    story.createdBy != userId &&
    !story.narratorIds.contains(elderPersonId);

/// The question shown when the take started, else [fallback] ("A story from
/// …"), never longer than a title may be.
String elderTitle(String? question, String fallback) {
  final chosen = question == null || question.trim().isEmpty
      ? fallback
      : question.trim();
  final runes = chosen.runes;
  return runes.length <= StoryFormLimits.titleMax
      ? chosen
      : String.fromCharCodes(runes.take(StoryFormLimits.titleMax)).trimRight();
}
