import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart'
    show PersonGender;
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/domain/kinship.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/keep_person_switch.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// What the person sheet and the long-press menu can ask the page to do.
enum PersonAction { record, addRelative, edit, photos, seeAll }

/// Tap on a node: who they are, their voices, and quick actions.
/// Returns the action the user chose, if any.
Future<PersonAction?> showPersonSheet(
  BuildContext context, {
  required FamilyGraph graph,
  required String personId,
}) {
  unawaited(Analytics.capture('person_sheet_opened'));
  return showAppSheet<PersonAction>(
    context,
    handleInside: true,
    builder: (_) => PersonSheet(graph: graph, personId: personId),
  );
}

class PersonSheet extends ConsumerStatefulWidget {
  const PersonSheet({required this.graph, required this.personId, super.key});

  final FamilyGraph graph;
  final String personId;

  @override
  ConsumerState<PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends ConsumerState<PersonSheet> {
  String? _topic;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final graph = widget.graph;
    final person = graph.persons[widget.personId];
    if (person == null) return const SizedBox.shrink();
    final all = ref.watch(storyFeedProvider(const StoryFilter())).value ?? [];
    final mine = [
      for (final s in all)
        if (s.narratorIds.contains(person.id)) s,
    ];
    final shown = _topic == null
        ? mine
        : [
            for (final s in mine)
              if (s.topic == _topic) s,
          ];
    final topics = <String, int>{};
    for (final s in mine) {
      final t = s.topic;
      if (t != null) topics[t] = (topics[t] ?? 0) + 1;
    }
    final me = graph.meId;
    final relation = me == null
        ? null
        : l10n.kinshipLabel(kinshipKey(graph, me, person.id));
    final years = [
      person.approxBirthDate,
      person.approxDeathDate,
    ].whereType<String>().join(' — ');
    final minutes = (mine.fold<int>(0, (a, s) => a + s.durationSeconds) / 60)
        .round();
    final player = ref.read(audioPlayerControllerProvider.notifier);
    // Artboard: "Record her / him / yourself"; the name when gender is not set.
    final recordLabel = me == person.id
        ? l10n.personRecordSelf
        : switch (person.gender) {
            PersonGender.female => l10n.personRecordHer,
            PersonGender.male => l10n.personRecordHim,
            null => l10n.personRecordWith(person.fullName),
          };

    return ListView(
      shrinkWrap: true,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.section,
        0,
        AppDimens.section,
        AppDimens.xxl,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Artboard PersonSheet: an 88px portrait with the initial.
            PersonAvatar(
              name: person.fullName,
              size: AppDimens.avatarLarge,
              cornerRadius: AppDimens.radiusAvatarLarge,
            ),
            SizedBox(width: AppDimens.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.fullName,
                    style: AppTextStyles.headline.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  if (relation != null && me != person.id)
                    Text(
                      relation,
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (years.isNotEmpty)
                    Text(
                      years,
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  if (mine.isNotEmpty)
                    Text(
                      l10n.personVoicesSummary(mine.length, minutes),
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            // Artboard PersonSheet: an X at the end of the header row.
            AppIconButton(
              icon: AdaptiveIcons.close(context),
              tooltip: MaterialLocalizations.of(context).closeButtonLabel,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
        SizedBox(height: AppDimens.lg),
        // Artboard: two equal buttons; with no voices the first one is a
        // disabled "No voices yet".
        _ActionButtons(
          recordLabel: recordLabel,
          playAllLabel: mine.isEmpty
              ? l10n.personNoVoicesYet
              : l10n.personPlayAll,
          playAll: AppButton.primary(
            horizontalPadding: AppDimens.lg,
            label: mine.isEmpty ? l10n.personNoVoicesYet : l10n.personPlayAll,
            icon: mine.isEmpty ? null : AdaptiveIcons.play(context),
            onPressed: mine.isEmpty
                ? null
                : () {
                    unawaited(Analytics.capture('person_play_all'));
                    unawaited(player.playQueue(mine, from: 'person'));
                    Navigator.of(context).pop();
                  },
          ),
          record: AppButton.secondary(
            horizontalPadding: AppDimens.lg,
            label: recordLabel,
            icon: AdaptiveIcons.record(context),
            color: context.hk.record,
            onPressed: () => Navigator.of(context).pop(PersonAction.record),
          ),
        ),
        KeepPersonSwitch(personId: person.id),
        if (topics.isNotEmpty) ...[
          SizedBox(height: AppDimens.lg),
          AppSectionLabel(l10n.personTopics),
          SizedBox(height: AppDimens.sm),
          Wrap(
            spacing: AppDimens.sm,
            // The 40-high chips keep a 48 tap area, so the 8px gap between
            // rows is already there.
            children: [
              for (final e in topics.entries)
                AppChip(
                  style: AppChipStyle.topic,
                  label: topicLabel(l10n, e.key),
                  trailing: Text(
                    '${e.value}',
                    style: AppTextStyles.countBadge.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  selected: _topic == e.key,
                  onTap: () =>
                      setState(() => _topic = _topic == e.key ? null : e.key),
                ),
            ],
          ),
        ],
        SizedBox(height: AppDimens.lg),
        Row(
          children: [
            Expanded(child: AppSectionLabel(l10n.personVoices)),
            if (shown.length > 3)
              AppButton.text(
                onPressed: () => Navigator.of(context).pop(PersonAction.seeAll),
                label: l10n.personSeeAll(shown.length),
              ),
          ],
        ),
        for (final s in shown.take(3))
          _VoiceRow(
            title: s.title,
            meta: s.topic == null ? null : topicLabel(l10n, s.topic!),
            duration: _mmss(s.durationSeconds),
            playLabel: l10n.storyPlay,
            onPlay: () => unawaited(player.playStory(s, from: 'person')),
          ),
        if (mine.isEmpty) ...[
          Padding(
            padding: EdgeInsetsDirectional.only(top: AppDimens.sm),
            child: Text(
              l10n.personNoStories,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (ref.watch(interviewPromptsEnabledProvider).value ?? false)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).maybePop();
                  unawaited(router.push(AppRoutes.promptsFrom('person')));
                },
                label: l10n.promptsTitle,
              ),
            ),
        ],
        SizedBox(height: AppDimens.lg),
        Wrap(
          spacing: AppDimens.sm,
          runSpacing: AppDimens.sm,
          children: [
            AppButton.text(
              onPressed: () => Navigator.of(context).pop(PersonAction.photos),
              label: l10n.personPhotos,
            ),
            AppButton.text(
              onPressed: () => Navigator.of(context).pop(PersonAction.edit),
              label: l10n.editPerson,
            ),
            AppButton.text(
              onPressed: () =>
                  Navigator.of(context).pop(PersonAction.addRelative),
              label: l10n.personAddRelative,
            ),
          ],
        ),
      ],
    );
  }
}

/// Long press on a node: the same quick actions the sheet has, nothing else.
Future<PersonAction?> showPersonQuickMenu(
  BuildContext context, {
  required String name,
}) {
  final l10n = context.l10n;
  return showAppSheet<PersonAction>(
    context,
    builder: (sheet) => Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg,
      ),
      child: AppGroupCard(
        children: [
          AppPressable(
            onTap: () => Navigator.of(sheet).pop(PersonAction.record),
            child: AppListRow(
              leading: Icon(AdaptiveIcons.record(sheet)),
              title: l10n.personRecordWith(name),
            ),
          ),
          AppPressable(
            onTap: () => Navigator.of(sheet).pop(PersonAction.addRelative),
            child: AppListRow(
              leading: Icon(AdaptiveIcons.invite(sheet)),
              title: l10n.personAddRelative,
            ),
          ),
          AppPressable(
            onTap: () => Navigator.of(sheet).pop(PersonAction.edit),
            child: AppListRow(
              leading: Icon(AdaptiveIcons.account(sheet)),
              title: l10n.editPerson,
            ),
          ),
        ],
      ),
    ),
  );
}

/// "2:34", the same duration format as the story cards.
String _mmss(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// One voice in the sheet (artboard PersonSheet): an olive-tint play
/// button, the title and topic, and the duration at the end.
class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.title,
    required this.duration,
    required this.playLabel,
    required this.onPlay,
    this.meta,
  });

  final String title;
  final String? meta;
  final String duration;
  final String playLabel;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onPlay,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: AppDimens.sm),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: '$playLabel: $title',
              child: Container(
                width: AppDimens.targetMin,
                height: AppDimens.targetMin,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AdaptiveIcons.play(context),
                  color: scheme.primary,
                  size: AppDimens.iconMd,
                ),
              ),
            ),
            SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  if (meta != null)
                    Text(
                      meta!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: AppDimens.md),
            Text(
              duration,
              textDirection: TextDirection.ltr,
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.playAll,
    required this.record,
    required this.recordLabel,
    required this.playAllLabel,
  });

  final Widget playAll;
  final Widget record;
  final String recordLabel;
  final String playAllLabel;

  /// Width one button needs to show [label] on a single line, with its icon
  /// and padding (the same numbers AppButton uses).
  double _needed(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        // As AppButton paints it: the surrounding default style, then label.
        style: DefaultTextStyle.of(context).style.merge(AppTextStyles.label),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.width +
        AppDimens.iconMd +
        AppDimens.sm +
        2 * AppDimens.lg +
        2;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final half = (box.maxWidth - AppDimens.gap10) / 2;
        final fits =
            _needed(context, recordLabel) <= half &&
            _needed(context, playAllLabel) <= half;
        if (fits) {
          return Row(
            children: [
              Expanded(child: playAll),
              SizedBox(width: AppDimens.gap10),
              Expanded(child: record),
            ],
          );
        }
        return Column(
          children: [
            playAll,
            SizedBox(height: AppDimens.sm),
            record,
          ],
        );
      },
    );
  }
}
