import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/presentation/feed_filters.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The story search screen, drawn from plain values so tests and goldens
/// can render every state without a backend.
class StorySearchView extends StatelessWidget {
  const StorySearchView({
    required this.controller,
    required this.query,
    required this.results,
    required this.narratorNames,
    required this.onChanged,
    required this.onClear,
    required this.onOpen,
    required this.onPlay,
    this.options = const FeedFilterOptions(
      narrators: [],
      topics: [],
      decades: [],
    ),
    this.selection = const FeedSelection(),
    this.onSelectionChanged,
    this.isDemo = false,
    this.playingStoryId,
    this.loadingStoryId,
    this.onRetry,
    this.grouped = false,
    this.people = const [],
    this.onOpenPerson,
    this.recents = const [],
    this.onRecent,
    this.onRemoveRecent,
    this.onClearRecents,
    this.onSubmitted,
    this.inWords = const [],
    this.onOpenWords,
    super.key,
  });

  /// The text field's controller (the page owns it).
  final TextEditingController controller;

  /// The query the results are for: the typed text after the debounce.
  final String query;

  /// The matches for [query]. Loading and error come from the feed itself.
  final AsyncValue<List<Story>> results;
  final Map<String, String> narratorNames;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<Story> onOpen;
  final ValueChanged<Story> onPlay;

  /// The topic and decade chips under the field (moved here from Home) and
  /// the one selected per kind. Empty options show no row.
  final FeedFilterOptions options;
  final FeedSelection selection;
  final ValueChanged<FeedSelection>? onSelectionChanged;
  final bool isDemo;
  final String? playingStoryId;
  final String? loadingStoryId;
  final VoidCallback? onRetry;

  /// Spec 16: "People" and "Stories" sections and recent searches.
  final bool grouped;

  /// The people matching [query] by name.
  final List<Person> people;
  final ValueChanged<Person>? onOpenPerson;

  /// Newest first; shown before anything is searched.
  final List<String> recents;
  final ValueChanged<String>? onRecent;
  final ValueChanged<String>? onRemoveRecent;
  final VoidCallback? onClearRecents;
  final ValueChanged<String>? onSubmitted;

  /// Stories whose written words match (spec 10), with the matching line.
  final List<(Story, WordsHit)> inWords;
  final void Function(Story, WordsHit)? onOpenWords;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      body: Column(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppDimens.lg,
              AppDimens.sm,
              AppDimens.lg,
              AppDimens.lg,
            ),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => AppTextField(
                fieldKey: const Key('search_field'),
                label: s.searchFieldLabel,
                hint: s.searchStoriesHint,
                controller: controller,
                autofocus: true,
                maxLength: kSearchQueryMaxLength,
                prefixIcon: AdaptiveIcons.search(context),
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                trailing: value.text.isEmpty
                    ? null
                    : AppIconButton(
                        key: const Key('search_clear_button'),
                        icon: AdaptiveIcons.close(context),
                        tooltip: s.searchClear,
                        onPressed: onClear,
                      ),
              ),
            ),
          ),
          if (onSelectionChanged != null &&
              (options.topics.isNotEmpty ||
                  options.decades.isNotEmpty ||
                  !selection.isAll))
            FeedFilterRow(
              options: options,
              selection: selection,
              onChanged: onSelectionChanged!,
              includeNarrators: false,
            ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    return switch (results) {
      AsyncData(value: final found) => _found(context, found),
      AsyncLoading() => const LoadingView(skeleton: SkeletonKind.story),
      AsyncError(:final error) => ErrorView(
        failure: AppFailure.from(error),
        onRetry: onRetry,
      ),
    };
  }

  Widget _found(BuildContext context, List<Story> found) {
    final s = context.l10n;
    final noQuery = normalizeForSearch(query).isEmpty;
    if (noQuery && selection.isAll) return _start(context);
    final persons = grouped && !noQuery ? people : const <Person>[];
    final words = noQuery ? const <(Story, WordsHit)>[] : inWords;
    if (found.isEmpty && persons.isEmpty && words.isEmpty) {
      return EmptyView(
        title: s.searchNoResultsTitle,
        message: noQuery ? s.searchHelper : s.searchNoResults(_shown(query)),
        icon: AdaptiveIcons.search(context),
      );
    }
    final head = <Widget>[
      if (persons.isNotEmpty) ...[
        _header(s.searchPeople),
        for (final person in persons) _person(context, person),
        SizedBox(height: AppDimens.lg),
      ],
      if (grouped && found.isNotEmpty) _header(s.stories),
    ];
    final tail = <Widget>[
      if (words.isNotEmpty) ...[
        _header(s.searchInWords),
        for (final (story, hit) in words) _wordsHit(context, story, hit),
      ],
    ];
    // Built lazily: a large family's list stays fast.
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg,
      ),
      itemCount: head.length + found.length + tail.length,
      itemBuilder: (context, index) {
        if (index < head.length) return head[index];
        final i = index - head.length;
        if (i >= found.length) return tail[i - found.length];
        final story = found[i];
        return Padding(
          padding: EdgeInsetsDirectional.only(bottom: AppDimens.lg),
          child: FadeSlideIn(
            index: i,
            child: StoryCard(
              title: story.title,
              narratorName: _narrator(story, s.feedNarratorFallback),
              dateLabel: story.approxDateLabel,
              duration: _duration(story),
              topicLabel: story.topic == null
                  ? null
                  : topicLabel(s, story.topic!),
              isSample: isDemo,
              isPlaying: story.id == playingStoryId,
              isLoading: story.id == loadingStoryId,
              onOpen: () => onOpen(story),
              onPlay: () => onPlay(story),
            ),
          ),
        );
      },
    );
  }

  Widget _wordsHit(BuildContext context, Story story, WordsHit hit) {
    final time = localizedDigits(
      '${hit.startMs ~/ 60000}:'
      '${(hit.startMs ~/ 1000 % 60).toString().padLeft(2, '0')}',
      Localizations.localeOf(context),
    );
    final style = AppTextStyles.body.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
    );
    final play = context.l10n.transcriptPlayFrom(time, hit.snippet);
    return Semantics(
      key: Key('search_words_${story.id}'),
      button: true,
      label: '${story.title}. $play',
      excludeSemantics: true,
      onTap: () => onOpenWords?.call(story, hit),
      child: AppCard(
        onTap: () => onOpenWords?.call(story, hit),
        child: Padding(
          padding: EdgeInsets.all(AppDimens.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                story.title,
                textDirection: contentDirection(story.title),
                textAlign: TextAlign.start,
                style: AppTextStyles.label,
              ),
              SizedBox(height: AppDimens.xs),
              Text(
                hit.snippet,
                textDirection: contentDirection(hit.snippet),
                textAlign: TextAlign.start,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
              Text(
                time,
                style: AppTextStyles.caption.copyWith(
                  color: context.hk.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Nothing searched yet: the hint, and the recent searches.
  Widget _start(BuildContext context) {
    final s = context.l10n;
    final helper = Text(
      s.searchHelper,
      key: const Key('search_helper'),
      style: AppTextStyles.body.copyWith(color: context.hk.inkSoft),
    );
    final padding = EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg);
    if (!grouped || recents.isEmpty) {
      return Padding(
        padding: padding,
        child: Align(alignment: AlignmentDirectional.topStart, child: helper),
      );
    }
    return ListView(
      padding: padding,
      children: [
        helper,
        SizedBox(height: AppDimens.lg),
        Row(
          children: [
            Expanded(child: _header(s.searchRecent)),
            AppButton.text(
              key: const Key('search_recent_clear'),
              label: s.searchRecentClear,
              onPressed: onClearRecents,
            ),
          ],
        ),
        for (final recent in recents) _recent(context, recent),
        SizedBox(height: AppDimens.lg),
      ],
    );
  }

  Widget _header(String title) => Padding(
    padding: EdgeInsetsDirectional.only(bottom: AppDimens.sm),
    child: Semantics(header: true, child: AppSectionLabel(title)),
  );

  Widget _person(BuildContext context, Person person) => _row(
    context,
    key: Key('search_person_${person.id}'),
    label: person.fullName,
    leading: ExcludeSemantics(child: PersonAvatar(name: person.fullName)),
    onTap: () => onOpenPerson?.call(person),
  );

  Widget _recent(BuildContext context, String recent) => Row(
    children: [
      Expanded(
        child: _row(
          context,
          key: Key('search_recent_$recent'),
          label: recent,
          leading: Icon(
            AdaptiveIcons.search(context),
            size: AppDimens.iconSm,
            color: context.hk.inkSoft,
          ),
          onTap: () => onRecent?.call(recent),
        ),
      ),
      AppIconButton(
        key: Key('search_recent_remove_$recent'),
        icon: AdaptiveIcons.close(context),
        tooltip: context.l10n.searchRecentRemove(recent),
        onPressed: () => onRemoveRecent?.call(recent),
      ),
    ],
  );

  Widget _row(
    BuildContext context, {
    required Key key,
    required String label,
    required Widget leading,
    required VoidCallback onTap,
  }) => Semantics(
    key: key,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: AppPressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: AppDimens.menuRow),
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(vertical: AppDimens.xs),
          child: Row(
            children: [
              leading,
              SizedBox(width: AppDimens.md),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// The query as typed, trimmed and cut so a pasted wall of text cannot
  /// fill the empty state.
  static String _shown(String query) {
    final q = query.trim();
    return q.length <= 40 ? q : '${q.substring(0, 40)}…';
  }

  String _narrator(Story story, String fallback) {
    for (final id in story.narratorIds) {
      final name = narratorNames[id];
      if (name != null) return name;
    }
    return fallback;
  }

  static String _duration(Story story) {
    final m = story.durationSeconds ~/ 60;
    final sec = (story.durationSeconds % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }
}
