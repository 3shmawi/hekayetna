import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// What the member does from the story page's "More" menu.
enum StoryMenuAction {
  edit,
  whoCanListen,
  writeWords,
  leaveOutOfWords,
  includeInWords,
  delete,
}

/// The story page, drawn from plain values so every state can be tested
/// and captured without a backend.
class StoryView extends StatelessWidget {
  const StoryView({
    required this.story,
    required this.player,
    required this.narratorName,
    required this.isCreator,
    required this.visibilityNote,
    required this.onToggle,
    required this.onSeek,
    required this.onSpeed,
    required this.onMenu,
    this.recordedBy,
    this.waitingToSend = false,
    this.people = const [],
    this.photos,
    this.onPersonTap,
    this.sending,
    this.resumeFrom,
    this.onContinue,
    this.onWords,
    this.wordsActions = const [],
    this.onReport,
    super.key,
  });

  final Story story;

  /// The app-wide player state; only used while it holds this story.
  final PlayerState player;
  final String narratorName;
  final String? recordedBy;

  /// A change to this story hasn't reached the server yet (spec 12).
  final bool waitingToSend;
  final bool isCreator;
  final String visibilityNote;
  final List<Person> people;

  /// The photos grid, when the story links photos.
  final Widget? photos;
  final VoidCallback onToggle;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onSpeed;
  final ValueChanged<StoryMenuAction> onMenu;
  final ValueChanged<Person>? onPersonTap;

  /// Set while the story is being sent (spec 13).
  final CardSending? sending;

  /// Where the member stopped last time (spec 14); offered while the player
  /// is not on this story.
  final Duration? resumeFrom;
  final VoidCallback? onContinue;

  /// Opens the words of the story (spec 10); null when it has none.
  final VoidCallback? onWords;

  /// The creator's choices about words, added to the "More" menu.
  final List<StoryMenuAction> wordsActions;

  /// Reports a story someone else recorded; never offered for your own.
  final VoidCallback? onReport;

  bool get _mine => player.storyId == story.id;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final total = _mine && player.duration > Duration.zero
        ? player.duration
        : Duration(seconds: story.durationSeconds);
    final position = _mine ? player.position : Duration.zero;
    final meta = [
      ?story.approxDateLabel,
      ?recordedBy,
      if (waitingToSend) s.waitingToSend,
    ].join(' · ');
    return AppScaffold(
      actions: [
        if (!isCreator && onReport != null)
          AppMenuButton<bool>(
            tooltip: s.storyMore,
            onSelected: (_) => onReport!(),
            items: [
              AppMenuItem(
                key: const Key('story_report'),
                value: true,
                label: s.report,
                icon: AdaptiveIcons.report(context),
              ),
            ],
          ),
        if (isCreator) ...[
          AppIconButton(
            icon: AdaptiveIcons.lock(context),
            tooltip: s.storyWhoCanListen,
            onPressed: () => onMenu(StoryMenuAction.whoCanListen),
          ),
          AppMenuButton<StoryMenuAction>(
            tooltip: s.storyMore,
            onSelected: onMenu,
            items: [
              AppMenuItem(
                value: StoryMenuAction.edit,
                label: s.storyEditDetails,
              ),
              AppMenuItem(
                value: StoryMenuAction.whoCanListen,
                label: s.storyWhoCanListen,
              ),
              for (final action in wordsActions)
                AppMenuItem(
                  value: action,
                  label: switch (action) {
                    StoryMenuAction.writeWords => s.transcriptMenuRequest,
                    StoryMenuAction.leaveOutOfWords => s.transcriptMenuLeaveOut,
                    _ => s.transcriptMenuInclude,
                  },
                ),
              AppMenuItem(
                value: StoryMenuAction.delete,
                label: s.storyDelete,
                destructive: true,
              ),
            ],
          ),
        ],
      ],
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          0,
          AppDimens.lg,
          AppDimens.lg,
        ),
        children: [
          if (story.topic != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppTag(topicLabel(s, story.topic!)),
            ),
          SizedBox(height: AppDimens.sm),
          Text(
            story.title,
            textDirection: contentDirection(story.title),
            style: AppTextStyles.display,
          ),
          if (meta.isNotEmpty) ...[
            SizedBox(height: AppDimens.xs),
            Text(
              meta,
              textDirection: contentDirection(meta),
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (sending case final sending?) ...[
            SizedBox(height: AppDimens.sm),
            SendingLine(sending: sending),
          ],
          SizedBox(height: AppDimens.section),
          AudioPlayerCard(
            seed: story.id,
            subtitle: s.storyTold(narratorName),
            eyebrow: s.storyToldLabel,
            name: narratorName,
            nameDirection: contentDirection(narratorName),
            position: formatClock(position),
            duration: formatClock(total),
            isPlaying: _mine && player.isPlaying,
            isLoading: _mine && player.status == PlayerStatus.loading,
            speed: formatSpeed(player.speed),
            positionExact: position,
            durationExact: total,
            speedFactor: player.speed,
            onToggle: onToggle,
            onSeek: (fraction) => onSeek(
              Duration(milliseconds: (total.inMilliseconds * fraction).round()),
            ),
            onSpeed: onSpeed,
            // Older stories have no waveform: the card draws a steady pattern.
            waveform: [
              for (final v in story.waveform ?? const <int>[]) v / 100,
            ],
          ),
          if (onWords != null) ...[
            SizedBox(height: AppDimens.sm),
            AppButton.secondary(
              key: const Key('story_words'),
              label: s.transcriptWords,
              onPressed: onWords,
            ),
          ],
          if (resumeFrom case final at? when !_mine) ...[
            SizedBox(height: AppDimens.sm),
            AppButton.secondary(
              key: const Key('story_continue'),
              label: s.continueFrom(
                localizedDigits(
                  formatClock(at),
                  Localizations.localeOf(context),
                ),
              ),
              icon: AdaptiveIcons.play(context),
              onPressed: onContinue,
            ),
          ],
          if (_mine && player.status == PlayerStatus.error) ...[
            SizedBox(height: AppDimens.sm),
            Text(
              (player.failure ?? const UnknownFailure()).message(s),
              style: AppTextStyles.caption.copyWith(color: scheme.error),
            ),
          ],
          if (story.description != null && story.description!.isNotEmpty) ...[
            SizedBox(height: AppDimens.section),
            Text(
              story.description!,
              textDirection: contentDirection(story.description!),
              style: AppTextStyles.bodyLarge,
            ),
          ],
          if (people.isNotEmpty) ...[
            SizedBox(height: AppDimens.section),
            AppSectionLabel(s.storyInThisStory),
            SizedBox(height: AppDimens.md - AppDimens.xs / 2),
            Wrap(
              spacing: AppDimens.sm,
              runSpacing: AppDimens.sm,
              children: [
                for (final (i, p) in people.indexed)
                  AppChip(
                    label: p.fullName,
                    selected: false,
                    leading: PersonAvatar(
                      name: p.fullName,
                      size: AppDimens.avatarChip,
                      tone: i.isOdd
                          ? PersonAvatarTone.terracotta
                          : PersonAvatarTone.olive,
                    ),
                    onTap: () => onPersonTap?.call(p),
                  ),
              ],
            ),
          ],
          if (photos != null) ...[
            SizedBox(height: AppDimens.section),
            AppSectionLabel(s.photos),
            SizedBox(height: AppDimens.sm),
            photos!,
          ],
          SizedBox(height: AppDimens.section),
          ConsequenceBox(text: visibilityNote),
        ],
      ),
    );
  }

  static String formatClock(Duration d) {
    final m = d.inMinutes;
    final sec = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  static String formatSpeed(double speed) {
    final text = speed == speed.roundToDouble()
        ? speed.toStringAsFixed(0)
        : speed.toString();
    return '$text×';
  }
}

/// Loading skeleton, "not shared with you" and error, for the story page.
class StoryStateView extends StatelessWidget {
  const StoryStateView.loading({super.key})
    : notShared = false,
      failure = null,
      onRetry = null;
  const StoryStateView.notShared({super.key})
    : notShared = true,
      failure = null,
      onRetry = null;
  const StoryStateView.error({required this.failure, this.onRetry, super.key})
    : notShared = false;

  final bool notShared;
  final AppFailure? failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      body: notShared
          ? EmptyView(
              message: s.storyNotShared,
              icon: AdaptiveIcons.lock(context),
            )
          : failure != null
          ? ErrorView(failure: failure!, onRetry: onRetry)
          : const LoadingView(skeleton: SkeletonKind.story),
    );
  }
}

/// The direction of user-written text (a title, a name, a story): the first
/// strong letter decides, so an English title on an Arabic screen reads and
/// punctuates as English, and the other way round. App strings keep the
/// screen's own direction.
TextDirection contentDirection(String text) {
  for (final rune in text.runes) {
    if ((rune >= 0x0590 && rune <= 0x08FF) ||
        (rune >= 0xFB1D && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      return TextDirection.rtl;
    }
    if ((rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        (rune >= 0xC0 && rune <= 0x24F)) {
      return TextDirection.ltr;
    }
  }
  return TextDirection.ltr;
}
