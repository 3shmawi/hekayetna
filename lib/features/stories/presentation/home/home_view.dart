import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/ui/app_ui.dart' as ui show StoryVisibility;
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/home_sections.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_format.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_empty_state.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_header.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_search_field.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_section_title.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_skeleton.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/people_rail.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/story_preview.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The new Home (spec 11), drawn from plain values so tests and goldens can
/// render every state without a backend: header, search pill, people rail,
/// "New since your last visit" / "Earlier" (or "Stories") with glass cards.
class HomeView extends StatefulWidget {
  const HomeView({
    required this.stories,
    required this.now,
    required this.lastVisit,
    required this.selectedNarratorId,
    required this.personNames,
    required this.familyName,
    required this.isSoloFamily,
    required this.currentUserId,
    required this.player,
    required this.onInvite,
    required this.onSearch,
    required this.onPerson,
    required this.onPlay,
    required this.onOpen,
    required this.onMenuAction,
    required this.onRefresh,
    required this.onSeeQuestions,
    this.onRetry,
    this.questionSlot,
    this.anniversarySlot,
    this.memoriesSlot,
    this.onCardExpanded,
    this.onPreviewOpened,
    this.onPlayingCardVisible,
    this.waitingIds = const {},
    this.sending = const {},
    this.onPhoneIds = const {},
    this.onPhoneOnly,
    this.onToggleOnPhone,
    this.keepOptions,
    this.showAudience = false,
    this.canInviteToHear = false,
    super.key,
  });

  /// Loading shows skeletons, an error shows Retry, data shows the cards.
  final AsyncValue<List<Story>> stories;

  /// "Today" for the cards' dates.
  final DateTime now;

  /// When Home was last left (null: first visit, nothing is new).
  final DateTime? lastVisit;

  /// The person the rail filters by (null: All).
  final String? selectedNarratorId;

  /// Person id to full name.
  final Map<String, String> personNames;
  final String familyName;
  final bool isSoloFamily;
  final String? currentUserId;
  final PlayerState player;
  final VoidCallback onInvite;
  final VoidCallback onSearch;
  final ValueChanged<String?> onPerson;
  final ValueChanged<Story> onPlay;
  final ValueChanged<Story> onOpen;
  final void Function(Story story, StoryMenuActionV2 action) onMenuAction;
  final Future<void> Function() onRefresh;
  final VoidCallback onSeeQuestions;
  final VoidCallback? onRetry;

  /// The anniversary cards (spec 09), under the header.
  final Widget? anniversarySlot;

  /// The memories row (spec 15), under the people rail.
  final Widget? memoriesSlot;

  /// The question-of-the-week card, between the new and earlier lists.
  final Widget? questionSlot;
  final VoidCallback? onCardExpanded;

  /// The preview opened, `via` is `long_press` or `more_button`.
  final ValueChanged<String>? onPreviewOpened;

  /// Whether the playing story's card is on screen (the shell hides the
  /// mini player while it is).
  final ValueChanged<bool>? onPlayingCardVisible;

  /// Stories with a change the server doesn't have yet (spec 12).
  final Set<String> waitingIds;

  /// Stories being sent, by id (spec 13).
  final Map<String, CardSending> sending;

  /// Stories whose audio is on this phone (spec 14).
  final Set<String> onPhoneIds;

  /// Whether only those are shown; null hides the chip.
  final bool? onPhoneOnly;
  final VoidCallback? onToggleOnPhone;

  /// Whether the preview offers to keep a story or to remove it.
  final ({bool keep, bool remove}) Function(Story story)? keepOptions;

  /// Whether the member's own cards say who can hear them (spec 16).
  final bool showAudience;

  /// Whether the preview offers "Invite someone to hear this".
  final bool canInviteToHear;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final GlobalKey _scrollKey = GlobalKey();
  final GlobalKey _playingKey = GlobalKey();
  bool? _playingVisible;

  void _checkPlayingVisible() {
    if (!mounted) return;
    final viewport = _scrollKey.currentContext?.findRenderObject();
    final card = _playingKey.currentContext?.findRenderObject();
    var visible = false;
    if (viewport is RenderBox &&
        card is RenderBox &&
        viewport.attached &&
        card.attached &&
        card.hasSize) {
      final top = card.localToGlobal(Offset.zero, ancestor: viewport).dy;
      visible = top < viewport.size.height && top + card.size.height > 0;
    }
    if (visible == _playingVisible) return;
    _playingVisible = visible;
    widget.onPlayingCardVisible?.call(visible);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPlayingVisible());
    return Material(
      type: MaterialType.transparency,
      child: BrandBackground(
        child: SafeArea(
          bottom: false,
          child: NotificationListener<ScrollNotification>(
            onNotification: (_) {
              _checkPlayingVisible();
              return false;
            },
            child: RefreshIndicator.adaptive(
              onRefresh: widget.onRefresh,
              child: CustomScrollView(
                key: _scrollKey,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: _slivers(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _slivers(BuildContext context) {
    final data = widget.stories.value;
    final empty = data != null && data.isEmpty;
    final bottom = MediaQuery.paddingOf(context).bottom + AppDimens.homeGap;
    final side = EdgeInsets.symmetric(horizontal: AppDimens.homeSide);
    return [
      SliverPadding(
        padding: side.copyWith(top: AppDimens.sm),
        sliver: SliverToBoxAdapter(
          child: HomeHeader(
            familyName: widget.familyName,
            isSoloFamily: widget.isSoloFamily,
            onInvite: widget.onInvite,
          ),
        ),
      ),
      if (widget.anniversarySlot case final slot?)
        SliverPadding(
          padding: side.copyWith(top: AppDimens.homeGap),
          sliver: SliverToBoxAdapter(child: slot),
        ),
      if (empty)
        SliverPadding(
          padding: side.copyWith(bottom: bottom),
          sliver: SliverToBoxAdapter(
            child: HomeEmptyState(onSeeQuestions: widget.onSeeQuestions),
          ),
        )
      else ...[
        SliverPadding(
          padding: side.copyWith(top: AppDimens.homeGap - AppDimens.xs),
          sliver: SliverToBoxAdapter(
            child: HomeSearchField(onTap: widget.onSearch),
          ),
        ),
        ..._body(context, data, side, bottom),
      ],
    ];
  }

  List<Widget> _body(
    BuildContext context,
    List<Story>? data,
    EdgeInsets side,
    double bottom,
  ) {
    if (data == null) {
      return switch (widget.stories) {
        AsyncError(:final error) => [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorView(
              failure: AppFailure.from(error),
              onRetry: widget.onRetry,
            ),
          ),
        ],
        _ => [
          SliverPadding(
            padding: EdgeInsetsDirectional.only(
              top: AppDimens.homeGap,
              bottom: bottom,
            ),
            sliver: const SliverToBoxAdapter(child: HomeSkeleton()),
          ),
        ],
      };
    }
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    final onPhoneOnly = widget.onPhoneOnly ?? false;
    final sections = HomeSections.build(
      stories: onPhoneOnly
          ? [
              for (final s in data)
                if (widget.onPhoneIds.contains(s.id)) s,
            ]
          : data,
      lastVisit: widget.lastVisit,
      narratorId: widget.selectedNarratorId,
    );
    final rail = [
      for (final id in sections.railNarratorIds)
        if (widget.personNames[id] case final name?)
          RailPerson(
            id: id,
            name: name,
            hasNew: sections.narratorsWithNew.contains(id),
          ),
    ];
    var index = 0;
    Widget card(Story story) => Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppDimens.md),
      child: CardEnter(index: index++, child: _card(context, story, sections)),
    );
    final hasNew = sections.newStories.isNotEmpty;
    final shown = sections.newStories.length + sections.earlier.length;
    return [
      SliverPadding(
        padding: EdgeInsetsDirectional.only(top: AppDimens.homeGap),
        sliver: SliverToBoxAdapter(
          child: PeopleRail(
            people: rail,
            selectedId: widget.selectedNarratorId,
            onSelect: widget.onPerson,
            onPhoneOnly: widget.onPhoneOnly,
            onToggleOnPhone: widget.onToggleOnPhone,
          ),
        ),
      ),
      if (widget.memoriesSlot case final slot?)
        SliverPadding(
          padding: EdgeInsetsDirectional.only(top: AppDimens.homeGap),
          sliver: SliverToBoxAdapter(child: slot),
        ),
      SliverPadding(
        padding: side.copyWith(top: AppDimens.homeGap, bottom: bottom),
        sliver: SliverList(
          delegate: SliverChildListDelegate([
            if (shown == 0)
              EmptyView(
                message: onPhoneOnly ? s.nothingOnPhone : s.noStoriesBody,
                icon: AdaptiveIcons.stories(context),
              ),
            if (hasNew) ...[
              Padding(
                padding: EdgeInsetsDirectional.only(bottom: AppDimens.md),
                child: HomeSectionTitle(
                  title: s.homeNewSince,
                  trailing: s.homeNewCount(
                    localizedDigits('${sections.newStories.length}', locale),
                  ),
                ),
              ),
              for (final story in sections.newStories) card(story),
            ],
            if (widget.questionSlot != null)
              Padding(
                padding: EdgeInsetsDirectional.only(bottom: AppDimens.homeGap),
                child: widget.questionSlot,
              ),
            if (sections.earlier.isNotEmpty) ...[
              Padding(
                padding: EdgeInsetsDirectional.only(
                  top: hasNew ? AppDimens.xs : 0,
                  bottom: AppDimens.md,
                ),
                child: HomeSectionTitle(
                  title: hasNew ? s.homeEarlier : s.stories,
                ),
              ),
              for (final story in sections.earlier) card(story),
            ],
          ]),
        ),
      ),
    ];
  }

  Widget _card(BuildContext context, Story story, HomeSections sections) {
    final s = context.l10n;
    final names = widget.personNames;
    final narrators = [for (final id in story.narratorIds) ?names[id]];
    final narrator = narrators.isEmpty
        ? s.feedNarratorFallback
        : narrators.join(
            Localizations.localeOf(context).languageCode == 'ar' ? '، ' : ', ',
          );
    final people = <CardPerson>[
      for (final id in story.peopleIds)
        if (names[id] case final n?) (n, nameInitial(n)),
    ];
    final player = widget.player;
    final isThis = player.storyId == story.id;
    final subtitle = widget.waitingIds.contains(story.id)
        ? s.waitingToSend
        : homeSubtitle(context, story, widget.now);
    return HomeStoryCard(
      key: isThis ? _playingKey : ValueKey(story.id),
      title: story.title,
      sending: widget.sending[story.id],
      onPhone: widget.onPhoneIds.contains(story.id),
      narratorName: narrator,
      subtitle: subtitle,
      audience:
          widget.showAudience &&
              widget.currentUserId != null &&
              story.createdBy == widget.currentUserId
          ? switch (story.visibility) {
              StoryVisibility.private => ui.StoryVisibility.onlyMe,
              StoryVisibility.selected => ui.StoryVisibility.selectedPeople,
              StoryVisibility.family => ui.StoryVisibility.wholeFamily,
            }
          : null,
      durationSeconds: story.durationSeconds,
      position: isThis ? player.position : null,
      progress: isThis ? player.progress : null,
      heights: [
        for (final v in story.waveform ?? const <int>[]) v / 100,
      ].ifEmpty(() => pseudoWaveform(story.id)),
      people: people,
      isNew: sections.newStoryIds.contains(story.id),
      isPlaying: isThis && player.isPlaying,
      isLoading: isThis && player.status == PlayerStatus.loading,
      onPlay: () => widget.onPlay(story),
      onOpen: () => widget.onOpen(story),
      onMore: () => _preview(context, story, 'more_button', narrator, people),
      onLongPress: () =>
          _preview(context, story, 'long_press', narrator, people),
      onExpandedChanged: (open) {
        if (open) widget.onCardExpanded?.call();
      },
    );
  }

  Future<void> _preview(
    BuildContext context,
    Story story,
    String via,
    String narrator,
    List<CardPerson> people,
  ) async {
    widget.onPreviewOpened?.call(via);
    final keep = widget.keepOptions?.call(story);
    final action = await showStoryPreview(
      context,
      StoryPreviewData(
        narratorName: narrator,
        details:
            '${homeSubtitle(context, story, widget.now)} · '
            '${homeDuration(context, story.durationSeconds)}',
        title: story.title,
        people: people,
        canKeep: keep?.keep ?? false,
        canRemove: keep?.remove ?? false,
        // A family share is a snapshot: the newcomer would not hear it.
        canInviteToHear:
            widget.canInviteToHear &&
            story.visibility != StoryVisibility.family,
        isCreator:
            widget.currentUserId != null &&
            story.createdBy == widget.currentUserId,
      ),
    );
    if (action != null && mounted) widget.onMenuAction(story, action);
  }
}

extension on List<double> {
  List<double> ifEmpty(List<double> Function() fallback) =>
      isEmpty ? fallback() : this;
}
