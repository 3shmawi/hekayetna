import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/ui/app_ui.dart' as ui show StoryVisibility;
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_format.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/story_preview.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// A story as Home and Search show it: the [HomeStoryCard] built from a
/// [Story], with its preview (long press or the more button).
class FeedStoryCard extends StatelessWidget {
  const FeedStoryCard({
    required this.story,
    required this.personNames,
    required this.now,
    required this.player,
    required this.currentUserId,
    required this.onPlay,
    required this.onOpen,
    required this.onMenuAction,
    this.showAudience = false,
    this.isNew = false,
    this.waiting = false,
    this.sending,
    this.onPhone = false,
    this.keepOptions,
    this.canInviteToHear = false,
    this.onCardExpanded,
    this.onPreviewOpened,
    super.key,
  });

  final Story story;

  /// Person id to full name.
  final Map<String, String> personNames;

  /// "Today" for the card's date.
  final DateTime now;

  /// The player's state; only used when it holds this story.
  final PlayerState player;
  final String? currentUserId;
  final ValueChanged<Story> onPlay;
  final ValueChanged<Story> onOpen;
  final void Function(Story story, StoryMenuActionV2 action) onMenuAction;

  /// Whether the member's own card says who can hear it (spec 16).
  final bool showAudience;
  final bool isNew;

  /// A change the server doesn't have yet (spec 12).
  final bool waiting;

  /// Being sent (spec 13).
  final CardSending? sending;

  /// Its audio is on this phone (spec 14).
  final bool onPhone;

  /// Whether the preview offers to keep a story or to remove it.
  final ({bool keep, bool remove}) Function(Story story)? keepOptions;

  /// Whether the preview offers "Invite someone to hear this".
  final bool canInviteToHear;
  final VoidCallback? onCardExpanded;

  /// The preview opens, `via` is `long_press` or `more_button`.
  final ValueChanged<String>? onPreviewOpened;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final narrators = [for (final id in story.narratorIds) ?personNames[id]];
    final narrator = narrators.isEmpty
        ? s.feedNarratorFallback
        : narrators.join(
            Localizations.localeOf(context).languageCode == 'ar' ? '، ' : ', ',
          );
    final people = <CardPerson>[
      for (final id in story.peopleIds)
        if (personNames[id] case final n?) (n, nameInitial(n)),
    ];
    final isThis = player.storyId == story.id;
    final subtitle = waiting
        ? s.waitingToSend
        : homeSubtitle(context, story, now);
    final wave = [for (final v in story.waveform ?? const <int>[]) v / 100];
    return HomeStoryCard(
      title: story.title,
      sending: sending,
      onPhone: onPhone,
      narratorName: narrator,
      subtitle: subtitle,
      audience:
          showAudience &&
              currentUserId != null &&
              story.createdBy == currentUserId
          ? switch (story.visibility) {
              StoryVisibility.private => ui.StoryVisibility.onlyMe,
              StoryVisibility.selected => ui.StoryVisibility.selectedPeople,
              StoryVisibility.family => ui.StoryVisibility.wholeFamily,
            }
          : null,
      durationSeconds: story.durationSeconds,
      position: isThis ? player.position : null,
      progress: isThis ? player.progress : null,
      heights: wave.isEmpty ? pseudoWaveform(story.id) : wave,
      people: people,
      isNew: isNew,
      isPlaying: isThis && player.isPlaying,
      isLoading: isThis && player.status == PlayerStatus.loading,
      onPlay: () => onPlay(story),
      onOpen: () => onOpen(story),
      onMore: () => _preview(context, 'more_button', narrator, people),
      onLongPress: () => _preview(context, 'long_press', narrator, people),
      onExpandedChanged: (open) {
        if (open) onCardExpanded?.call();
      },
    );
  }

  Future<void> _preview(
    BuildContext context,
    String via,
    String narrator,
    List<CardPerson> people,
  ) async {
    onPreviewOpened?.call(via);
    final keep = keepOptions?.call(story);
    final action = await showStoryPreview(
      context,
      StoryPreviewData(
        narratorName: narrator,
        details:
            '${homeSubtitle(context, story, now)} · '
            '${homeDuration(context, story.durationSeconds)}',
        title: story.title,
        people: people,
        canKeep: keep?.keep ?? false,
        canRemove: keep?.remove ?? false,
        // A family share is a snapshot: the newcomer would not hear it.
        canInviteToHear:
            canInviteToHear && story.visibility != StoryVisibility.family,
        isCreator: currentUserId != null && story.createdBy == currentUserId,
      ),
    );
    // The card may be gone by now; the caller checks its own state.
    if (action != null) onMenuAction(story, action);
  }
}
