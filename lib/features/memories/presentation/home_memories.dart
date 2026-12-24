import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/memories/presentation/memories_row.dart';
import 'package:family_stories/features/memories/presentation/memory_actions.dart';
import 'package:family_stories/features/memories/presentation/memory_copy.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wires [MemoriesRow] to the providers; only build it when
/// [homeMemoriesProvider] is not empty.
class HomeMemories extends ConsumerWidget {
  const HomeMemories({required this.spaceId, super.key});

  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memories = ref.watch(homeMemoriesProvider(spaceId));
    final persons = ref.watch(personsProvider(spaceId)).value ?? const [];
    final names = {for (final p in persons) p.id: p.fullName};
    final locale = Localizations.localeOf(context);
    return MemoriesRow(
      cards: [
        for (final m in memories) memoryCard(context.l10n, locale, m, names),
      ],
      onOpen: (card) => openMemory(context, ref, card.memory),
      onHide: (card) => unawaited(hideMemory(ref, card.memory)),
      onFewer: (card) => unawaited(fewerMemories(ref, card.memory.kind)),
      onShown: (card) {
        ref.read(reminderPromptProvider.notifier).rowShown();
        unawaited(
          Analytics.capture('memory_shown', {'kind': card.memory.kind.slug}),
        );
      },
    );
  }
}
