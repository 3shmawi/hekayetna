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
    required this.storyCard,
    required this.onChanged,
    required this.onClear,
    this.options = const FeedFilterOptions(
      narrators: [],
      topics: [],
      decades: [],
    ),
    this.selection = const FeedSelection(),
    this.onSelectionChanged,
    this.onRetry,
    this.grouped = false,
    this.people = const [],
    this.storyCounts = const {},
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

  /// One result: the same card Home shows.
  final Widget Function(BuildContext context, Story story) storyCard;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  /// The topic and decade chips under the field (moved here from Home) and
  /// the one selected per kind. Empty options show no row.
  final FeedFilterOptions options;
  final FeedSelection selection;
  final ValueChanged<FeedSelection>? onSelectionChanged;
  final VoidCallback? onRetry;

  /// Spec 16: "People" and "Stories" sections and recent searches.
  final bool grouped;

  /// The people matching [query] by name.
  final List<Person> people;

  /// Person id to how many loaded stories they tell.
  final Map<String, int> storyCounts;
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
      // Home's look, with Cancel as the way out instead of a back chevron.
      brand: true,
      showBack: false,
      titleWidget: AppSearchField(
        controller: controller,
        label: s.searchFieldLabel,
        hint: s.searchStoriesHint,
        clearLabel: s.searchClear,
        autofocus: true,
        maxLength: kSearchQueryMaxLength,
        onChanged: onChanged,
        onSubmitted: (text) {
          _closeKeyboard();
          onSubmitted?.call(text);
        },
        onClear: onClear,
      ),
      actions: [_cancel(context)],
      body: Column(
        children: [
          if (onSelectionChanged != null &&
              (options.topics.isNotEmpty ||
                  options.decades.isNotEmpty ||
                  !selection.isAll))
            Padding(
              padding: EdgeInsets.only(top: AppDimens.xs),
              child: FeedFilterRow(
                options: options,
                selection: selection,
                onChanged: onSelectionChanged!,
                includeNarrators: false,
                chipStyle: AppChipStyle.glass,
              ),
            )
          else
            SizedBox(height: AppDimens.sm),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _cancel(BuildContext context) {
    final label = context.l10n.cancel;
    void leave() {
      _closeKeyboard();
      Navigator.of(context).maybePop();
    }

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: leave,
      child: AppPressable(
        key: const Key('search_cancel'),
        onTap: leave,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppDimens.searchFieldHeight,
            minWidth: AppDimens.searchFieldHeight,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: AppTextStyles.searchCancel(
                arabic: _arabic(context),
              ).copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ),
        ),
      ),
    );
  }

  static bool _arabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  static void _closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  /// A state that fills the screen but still scrolls, so a drag closes the
  /// keyboard and large text is never cut.
  Widget _scrollable(Widget child) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: child,
      ),
    ),
  );

  Widget _body(BuildContext context) {
    return switch (results) {
      AsyncData(value: final found) => _found(context, found),
      // The skeleton is a list of its own.
      AsyncLoading() => const LoadingView(skeleton: SkeletonKind.story),
      AsyncError(:final error) => _scrollable(
        ErrorView(failure: AppFailure.from(error), onRetry: onRetry),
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
      return _scrollable(
        EmptyView(
          title: s.searchNoResultsTitle,
          message: noQuery ? s.searchHelper : s.searchNoResults(_shown(query)),
          icon: AdaptiveIcons.search(context),
        ),
      );
    }
    final head = <Widget>[
      if (persons.isNotEmpty) ...[
        _header(context, s.searchPeople),
        _people(context, persons),
        SizedBox(height: AppDimens.lg),
      ],
      if (grouped && found.isNotEmpty) _header(context, s.stories),
    ];
    final tail = <Widget>[
      if (words.isNotEmpty) ...[
        _header(context, s.searchInWords),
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
        MediaQuery.paddingOf(context).bottom + AppDimens.lg,
      ),
      itemCount: head.length + found.length + tail.length,
      itemBuilder: (context, index) {
        if (index < head.length) return head[index];
        final i = index - head.length;
        if (i >= found.length) return tail[i - found.length];
        final story = found[i];
        return Padding(
          key: ValueKey('search_result_${story.id}'),
          padding: EdgeInsetsDirectional.only(bottom: AppDimens.md),
          child: CardEnter(index: i, child: storyCard(context, story)),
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
    void open() {
      _closeKeyboard();
      onOpenWords?.call(story, hit);
    }

    return Semantics(
      key: Key('search_words_${story.id}'),
      button: true,
      label: '${story.title}. $play',
      excludeSemantics: true,
      onTap: open,
      child: AppCard(
        onTap: open,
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
      return _scrollable(
        Padding(
          padding: padding,
          child: Align(alignment: AlignmentDirectional.topStart, child: helper),
        ),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: padding,
      children: [
        helper,
        SizedBox(height: AppDimens.lg),
        Row(
          children: [
            Expanded(child: _header(context, s.searchRecent)),
            AppButton.text(
              key: const Key('search_recent_clear'),
              label: s.searchRecentClear,
              onPressed: onClearRecents,
            ),
          ],
        ),
        Wrap(
          spacing: AppDimens.sm,
          children: [for (final r in recents) _recent(context, r)],
        ),
        SizedBox(height: AppDimens.lg),
      ],
    );
  }

  Widget _header(BuildContext context, String title) => Padding(
    padding: EdgeInsetsDirectional.only(bottom: AppDimens.sm),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: AppTextStyles.homeSmall(
          arabic: _arabic(context),
          weight: FontWeight.w600,
        ).copyWith(color: context.hk.inkSoft),
      ),
    ),
  );

  /// The matching people, one glass card with a line between rows.
  Widget _people(BuildContext context, List<Person> persons) => GlassSurface(
    radius: BorderRadius.circular(AppDimens.cardRadius),
    padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg),
    child: Column(
      children: [
        for (final (i, person) in persons.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: context.hk.line),
          _person(context, person),
        ],
      ],
    ),
  );

  Widget _person(BuildContext context, Person person) {
    final count = storyCounts[person.id] ?? 0;
    final stories = count == 0
        ? null
        : context.l10n.searchPersonStories(
            count,
            localizedDigits('$count', Localizations.localeOf(context)),
          );
    void open() {
      _closeKeyboard();
      onOpenPerson?.call(person);
    }

    final arabic = _arabic(context);
    return Semantics(
      key: Key('search_person_${person.id}'),
      button: true,
      label: [person.fullName, ?stories].join(', '),
      excludeSemantics: true,
      onTap: open,
      child: AppPressable(
        onTap: open,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.personRow),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(vertical: AppDimens.sm),
            child: Row(
              children: [
                PersonAvatar(
                  name: person.fullName,
                  size: AppDimens.personRowAvatar,
                ),
                SizedBox(width: AppDimens.md),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.personName(arabic: arabic)
                            .copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                      if (stories != null)
                        Text(
                          stories,
                          style: AppTextStyles.homeSmall(
                            arabic: arabic,
                            weight: FontWeight.w400,
                          ).copyWith(color: context.hk.inkSoft),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: AppDimens.sm),
                Icon(
                  AdaptiveIcons.forward(context),
                  size: AppDimens.iconSm,
                  color: context.hk.inkSoft,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A recent search: a chip that searches again, with its own remove. Both
  /// tap areas are 48 high; the pill behind them looks 40.
  Widget _recent(BuildContext context, String recent) {
    void again() {
      _closeKeyboard();
      onRecent?.call(recent);
    }

    final radius = BorderRadius.circular(AppDimens.radiusPill);
    final inset = (AppDimens.targetMin - AppDimens.topicChipHeight) / 2;
    return Stack(
      children: [
        Positioned.fill(
          top: inset,
          bottom: inset,
          child: GlassSurface(radius: radius, child: const SizedBox.expand()),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Semantics(
                key: Key('search_recent_$recent'),
                button: true,
                label: recent,
                excludeSemantics: true,
                onTap: again,
                child: AppPressable(
                  onTap: again,
                  borderRadius: radius,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: AppDimens.targetMin,
                      minWidth: AppDimens.targetMin,
                    ),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(start: AppDimens.lg),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          recent,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.tag.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              key: Key('search_recent_remove_$recent'),
              tooltip: context.l10n.searchRecentRemove(recent),
              icon: Icon(AdaptiveIcons.close(context), size: AppDimens.iconSm),
              color: context.hk.inkSoft,
              onPressed: () => onRemoveRecent?.call(recent),
              style: IconButton.styleFrom(
                fixedSize: Size.square(AppDimens.targetMin),
                splashFactory: context.isCupertino
                    ? NoSplash.splashFactory
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The query as typed, trimmed and cut so a pasted wall of text cannot
  /// fill the empty state.
  static String _shown(String query) {
    final q = query.trim();
    return q.length <= 40 ? q : '${q.substring(0, 40)}…';
  }
}
