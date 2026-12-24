import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/features/family/presentation/remembrance/anniversary_card.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The anniversary cards at the top of the feed or Home; only build it when
/// [feedAnniversariesProvider] is not empty.
class FeedAnniversaryCards extends ConsumerWidget {
  const FeedAnniversaryCards({required this.spaceId, super.key});

  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(feedAnniversariesProvider(spaceId));
    return Column(
      children: [
        for (final (i, card) in cards.indexed) ...[
          if (i > 0) SizedBox(height: AppDimens.md),
          AnniversaryCard(
            key: ValueKey('anniversary_${card.person.id}'),
            person: card.person,
            anniversary: card.anniversary,
            onPlay: () => playRemembered(ref, card.voice),
            onAddMemory: () => addMemory(context, card.person.id),
            onShown: ref.read(anniversaryShownProvider),
          ),
        ],
      ],
    );
  }
}
