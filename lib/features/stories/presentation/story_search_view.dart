import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/presentation/feed_filters.dart';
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
    if (noQuery && selection.isAll) {
      return Padding(
        padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: Text(
            s.searchHelper,
            key: const Key('search_helper'),
            style: AppTextStyles.body.copyWith(color: context.hk.inkSoft),
          ),
        ),
      );
    }
    if (found.isEmpty) {
      return EmptyView(
        title: s.searchNoResultsTitle,
        message: noQuery ? s.searchHelper : s.searchNoResults(_shown(query)),
        icon: AdaptiveIcons.search(context),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg,
      ),
      children: [
        for (final (i, story) in found.indexed) ...[
          FadeSlideIn(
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
          SizedBox(height: AppDimens.lg),
        ],
      ],
    );
  }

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
