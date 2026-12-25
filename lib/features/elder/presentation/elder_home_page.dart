import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/elder/domain/elder_logic.dart';
import 'package:family_stories/features/elder/presentation/elder_home_view.dart';
import 'package:family_stories/features/elder/presentation/elder_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ElderHomePage extends ConsumerWidget {
  const ElderHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final person = ref.watch(elderPersonProvider);
    final uid = ref.watch(currentUserIdProvider);
    final stories =
        ref.watch(storyFeedProvider(const StoryFilter())).value ??
        const <Story>[];
    final heard = ref.watch(elderHeardProvider).value;
    final lang = Localizations.localeOf(context).languageCode;
    return ElderHomeView(
      name: person?.fullName,
      gender: person?.gender?.name ?? 'other',
      // Nothing is counted until what was heard is known.
      newStories: heard == null
          ? 0
          : stories
                .where(
                  (s) => isNewForElder(
                    s,
                    heard: heard,
                    userId: uid,
                    elderPersonId: settings.elderPersonId,
                  ),
                )
                .length,
      question: ref.watch(elderQuestionProvider)?.text(lang).question,
      onTell: () => context.go(AppRoutes.elderRecord),
      onListen: () => context.go(AppRoutes.elderListen),
      onTurnOff: () => unawaited(_turnOff(context, ref)),
    );
  }

  Future<void> _turnOff(BuildContext context, WidgetRef ref) async {
    final setBy = ref.read(settingsControllerProvider).elderSetByName;
    if (!await confirmElderOff(context, setByName: setBy)) return;
    if (!context.mounted) return;
    ref.read(settingsControllerProvider.notifier).clearElderMode();
    unawaited(Analytics.capture('elder_mode_disabled'));
    ElderMode.active.value = false;
    context.go(AppRoutes.home);
  }
}
