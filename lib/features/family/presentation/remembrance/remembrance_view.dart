import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/remembrance/anniversary_card.dart';
import 'package:family_stories/features/family/presentation/remembrance/mercy_line.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_format.dart';
import 'package:family_stories/features/family/presentation/voice_row.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The page of someone who passed (spec 09), drawn from plain values so
/// tests and goldens can render every state without a backend. Calm on
/// purpose: no badges, no celebration.
class RemembranceView extends StatelessWidget {
  const RemembranceView({
    required this.person,
    required this.stories,
    required this.personNames,
    required this.anniversary,
    required this.onPlayVoice,
    required this.onPlayStory,
    required this.onAddMemory,
    required this.onSeeAll,
    required this.onEdit,
    required this.onDetails,
    this.photo,
    this.onRetry,
    this.onCardShown,
    this.footer,
    this.menu,
    super.key,
  });

  final Person person;

  /// Every story the member can hear.
  final AsyncValue<List<Story>> stories;

  /// Person id to full name, for the narrators of the memories.
  final Map<String, String> personNames;

  /// Set only in the days around an exact date of passing.
  final Anniversary? anniversary;
  final ImageProvider? photo;
  final ValueChanged<List<Story>> onPlayVoice;
  final ValueChanged<Story> onPlayStory;
  final VoidCallback onAddMemory;
  final VoidCallback onSeeAll;
  final VoidCallback onEdit;
  final VoidCallback onDetails;
  final VoidCallback? onRetry;
  final VoidCallback? onCardShown;

  /// Above the details link (the "keep on this phone" switch).
  final Widget? footer;

  /// Remove or report, beside the edit button.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);
    final years = lifeYears(person, locale);
    final data = stories.value;
    final voice = voiceOf(person.id, data ?? const []);
    final memories = memoriesOf(person.id, data ?? const []);
    final onPlay = voice.isEmpty ? null : () => onPlayVoice(voice);
    return AppScaffold(
      actions: [
        AppIconButton(
          key: const Key('remembrance_edit'),
          icon: AdaptiveIcons.edit(context),
          tooltip: s.editPerson,
          onPressed: onEdit,
        ),
        ?menu,
      ],
      body: ListView(
        // The page sits behind the tab bar: the last row scrolls above it.
        padding: EdgeInsets.all(
          AppDimens.xl,
        ).add(EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom)),
        children: [
          Center(
            child: _Portrait(name: person.fullName, photo: photo),
          ),
          SizedBox(height: AppDimens.lg),
          Text(
            person.fullName,
            textAlign: TextAlign.center,
            style: AppTextStyles.display.copyWith(color: scheme.onSurface),
          ),
          if (years.isNotEmpty)
            Text(
              years,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          MercyLine(person: person, textAlign: TextAlign.center),
          SizedBox(height: AppDimens.xl),
          if (anniversary case final value?)
            AnniversaryCard(
              person: person,
              anniversary: value,
              onPlay: onPlay,
              onAddMemory: onAddMemory,
              onShown: onCardShown,
            )
          else
            RemembranceActions(
              person: person,
              onPlay: onPlay,
              onAddMemory: onAddMemory,
            ),
          SizedBox(height: AppDimens.xl),
          if (data == null)
            switch (stories) {
              AsyncError(:final error) => ErrorView(
                failure: AppFailure.from(error),
                onRetry: onRetry,
              ),
              _ => const LoadingView(),
            }
          else ...[
            if (voice.isNotEmpty) ...[
              AppSectionLabel(
                s.remembranceOwnVoice(
                  genderKey(person),
                  person.fullName,
                  localizedDigits('${voice.length}', locale),
                ),
              ),
              for (final story in voice.take(3))
                VoiceRow(
                  title: story.title,
                  meta: story.topic == null
                      ? null
                      : topicLabel(s, story.topic!),
                  duration: voiceDuration(story.durationSeconds),
                  playLabel: s.storyPlay,
                  onPlay: () => onPlayStory(story),
                ),
              if (voice.length > 3)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton.text(
                    label: s.personSeeAll(voice.length),
                    onPressed: onSeeAll,
                  ),
                ),
              SizedBox(height: AppDimens.xl),
            ],
            AppSectionLabel(s.remembranceMemories),
            for (final story in memories)
              VoiceRow(
                title: story.title,
                meta: _narrators(story),
                avatarName: _narrators(story) ?? s.feedNarratorFallback,
                duration: voiceDuration(story.durationSeconds),
                playLabel: s.storyPlay,
                onPlay: () => onPlayStory(story),
              ),
            if (memories.isEmpty)
              Padding(
                padding: EdgeInsetsDirectional.only(top: AppDimens.sm),
                child: Text(
                  s.remembranceNoMemories,
                  style: AppTextStyles.body.copyWith(color: context.hk.inkSoft),
                ),
              ),
          ],
          SizedBox(height: AppDimens.xl),
          ?footer,
          AppButton.text(
            key: const Key('remembrance_details'),
            label: s.remembranceDetails,
            wrap: true,
            expand: true,
            onPressed: onDetails,
          ),
        ],
      ),
    );
  }

  /// The narrators' names, or null when none is known.
  String? _narrators(Story story) {
    final names = [for (final id in story.narratorIds) ?personNames[id]];
    return names.isEmpty ? null : names.join(' · ');
  }
}

/// The large portrait: the photo, or the initial, in a ring with a sand gap.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.name, this.photo});

  final String name;
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final size = AppDimens.portraitMemorial;
    final inner = size - 2 * (AppDimens.portraitRing + AppDimens.portraitGap);
    final initial = PersonAvatar(name: name, size: inner);
    return Container(
      key: const Key('remembrance_portrait'),
      width: size,
      height: size,
      padding: EdgeInsets.all(AppDimens.portraitGap),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.hk.sand,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary,
          width: AppDimens.portraitRing,
        ),
      ),
      child: photo == null
          ? initial
          : ClipOval(
              child: Image(
                image: photo!,
                fit: BoxFit.cover,
                semanticLabel: name,
                errorBuilder: (context, error, stack) => initial,
              ),
            ),
    );
  }
}
