import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// The line being said at [position]: the last one that has started, or -1.
int currentLine(List<TranscriptSegment> segments, Duration position) {
  var low = 0;
  var high = segments.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (segments[mid].startMs <= position.inMilliseconds) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low - 1;
}

/// The words of a story, drawn from plain values: every state can be tested
/// and captured without a backend. While the story plays, the line being said
/// is highlighted and kept in view until the person scrolls away.
class TranscriptView extends StatefulWidget {
  const TranscriptView({
    required this.words,
    required this.onLine,
    this.loading = false,
    this.failure,
    this.onReload,
    this.onTryAgain,
    this.position,
    this.onSearched,
    this.footer,
    super.key,
  });

  /// Null while loading, on an error, or when the story isn't shared.
  final StoryWords? words;
  final bool loading;
  final AppFailure? failure;
  final VoidCallback? onReload;

  /// Ask for the words again after a failure (creator only).
  final VoidCallback? onTryAgain;

  /// Where the player is in this story; null while it plays something else.
  final Duration? position;
  final ValueChanged<TranscriptSegment> onLine;

  /// Called with the number of matching lines after a search in the story.
  final ValueChanged<int>? onSearched;

  /// The mini player.
  final Widget? footer;

  @override
  State<TranscriptView> createState() => _TranscriptViewState();
}

class _TranscriptViewState extends State<TranscriptView> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _keys = <int, GlobalKey>{};
  var _following = true;
  var _query = '';

  List<TranscriptSegment> get _segments => widget.words?.segments ?? const [];

  int get _current => switch (widget.position) {
    final at? => currentLine(_segments, at),
    null => -1,
  };

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(TranscriptView old) {
    super.didUpdateWidget(old);
    final before = switch (old.position) {
      final at? => currentLine(old.words?.segments ?? const [], at),
      null => -1,
    };
    if (before != _current) _follow();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Brings the current line into view after this frame.
  void _follow() {
    if (!_following || _query.isNotEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(_current));
  }

  void _show(int index, {bool again = true}) {
    if (!mounted || !_following || index < 0 || !_scroll.hasClients) return;
    final line = _keys[index]?.currentContext;
    if (line != null) {
      final still = MediaQuery.disableAnimationsOf(context);
      Scrollable.ensureVisible(
        line,
        alignment: 0.3,
        duration: still ? Duration.zero : const Duration(milliseconds: 250),
      );
    } else if (again) {
      // Far away and not built yet: go near, then settle on it.
      _scroll.jumpTo(
        _scroll.position.maxScrollExtent * index / _segments.length,
      );
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _show(index, again: false),
      );
    }
  }

  void _resume() {
    setState(() => _following = true);
    _follow();
  }

  void _searchChanged(String text) {
    setState(() => _query = normalizeForSearch(tidyQuery(text)));
    if (_query.isNotEmpty) widget.onSearched?.call(_matches().length);
  }

  List<int> _matches() => [
    for (var i = 0; i < _segments.length; i++)
      if (_query.isEmpty ||
          normalizeForSearch(_segments[i].text).contains(_query))
        i,
  ];

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: context.l10n.transcriptTitle,
      body: Column(
        children: [
          Expanded(child: _body(context)),
          ?widget.footer,
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final s = context.l10n;
    final words = widget.words;
    if (words == null) {
      if (widget.loading) {
        return const LoadingView(skeleton: SkeletonKind.story);
      }
      final failure = widget.failure;
      return failure != null
          ? ErrorView(failure: failure, onRetry: widget.onReload)
          : EmptyView(
              message: s.storyNotShared,
              icon: AdaptiveIcons.lock(context),
            );
    }
    return switch (words.status) {
      null => EmptyView(message: s.transcriptNone),
      TranscriptStatus.queued || TranscriptStatus.processing => EmptyView(
        message: s.transcriptWaiting,
        actionLabel: widget.onReload == null ? null : s.transcriptCheckAgain,
        onAction: widget.onReload,
      ),
      TranscriptStatus.failed => EmptyView(
        message: s.transcriptFailed,
        icon: AdaptiveIcons.problem(context),
        actionLabel: widget.onTryAgain == null ? null : s.retry,
        onAction: widget.onTryAgain,
      ),
      TranscriptStatus.ready =>
        words.segments.isEmpty
            ? EmptyView(message: s.transcriptEmpty)
            : _lines(context),
    };
  }

  Widget _lines(BuildContext context) {
    final s = context.l10n;
    final shown = _matches();
    final current = _current;
    final padding = EdgeInsetsDirectional.symmetric(horizontal: AppDimens.lg);
    return Column(
      children: [
        Padding(
          padding: padding,
          child: AppTextField(
            fieldKey: const Key('transcript_search'),
            label: s.transcriptSearch,
            controller: _search,
            maxLength: kSearchQueryMaxLength,
            prefixIcon: AdaptiveIcons.search(context),
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: _searchChanged,
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              NotificationListener<UserScrollNotification>(
                onNotification: (n) {
                  if (_following &&
                      current >= 0 &&
                      n.direction != ScrollDirection.idle) {
                    setState(() => _following = false);
                  }
                  return false;
                },
                child: ListView.builder(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    AppDimens.lg,
                    AppDimens.sm,
                    AppDimens.lg,
                    AppDimens.xxxl * 2,
                  ),
                  itemCount: shown.length + 1,
                  itemBuilder: (context, at) {
                    if (at == 0) return _note(context, shown.isEmpty);
                    final i = shown[at - 1];
                    return _Line(
                      key: _keys[i] ??= GlobalKey(),
                      segment: _segments[i],
                      current: i == current,
                      onTap: () {
                        _following = true;
                        widget.onLine(_segments[i]);
                      },
                    );
                  },
                ),
              ),
              if (!_following && current >= 0 && _query.isEmpty)
                Align(
                  alignment: AlignmentDirectional.bottomCenter,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(bottom: AppDimens.sm),
                    child: AppButton.primary(
                      key: const Key('transcript_back_to_line'),
                      label: s.transcriptBackToLine,
                      onPressed: _resume,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _note(BuildContext context, bool noMatch) {
    final s = context.l10n;
    final style = AppTextStyles.caption.copyWith(color: context.hk.inkSoft);
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppDimens.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.transcriptNote, style: style),
          if (noMatch) ...[
            SizedBox(height: AppDimens.md),
            Text(s.transcriptNoMatch, style: AppTextStyles.body),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.segment,
    required this.current,
    required this.onTap,
    super.key,
  });

  final TranscriptSegment segment;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = localizedDigits(
      StoryView.formatClock(segment.start),
      Localizations.localeOf(context),
    );
    final ink = current ? scheme.onPrimaryContainer : scheme.onSurface;
    // Each line reads in its own language.
    final direction = contentDirection(segment.text);
    return Semantics(
      button: true,
      selected: current,
      label: context.l10n.transcriptPlayFrom(time, segment.text),
      excludeSemantics: true,
      onTap: onTap,
      child: AppPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimens.radiusMd),
        color: current ? scheme.primaryContainer : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.targetMin),
          child: Padding(
            padding: EdgeInsets.all(AppDimens.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  time,
                  style: AppTextStyles.caption.copyWith(
                    color: current ? ink : context.hk.inkSoft,
                  ),
                ),
                Text(
                  segment.text,
                  textDirection: direction,
                  textAlign: TextAlign.start,
                  style: AppTextStyles.bodyLarge.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
