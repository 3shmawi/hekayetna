import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/memories/presentation/memory_copy.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Today's memories on Home (spec 15): a horizontal row of glass cards. Plain
/// values in, choices out. A long press (or the matching screen reader
/// actions) offers to hide a memory or to see fewer like it.
class MemoriesRow extends StatefulWidget {
  const MemoriesRow({
    required this.cards,
    required this.onOpen,
    required this.onHide,
    required this.onFewer,
    this.onShown,
    super.key,
  });

  final List<MemoryCardData> cards;
  final ValueChanged<MemoryCardData> onOpen;
  final ValueChanged<MemoryCardData> onHide;
  final ValueChanged<MemoryCardData> onFewer;

  /// Each memory, once while the row lives.
  final ValueChanged<MemoryCardData>? onShown;

  @override
  State<MemoriesRow> createState() => _MemoriesRowState();
}

class _MemoriesRowState extends State<MemoriesRow> {
  final _shown = <String>{};

  void _report() {
    final report = widget.onShown;
    if (report == null) return;
    final fresh = [
      for (final card in widget.cards)
        if (_shown.add(card.memory.key)) card,
    ];
    if (fresh.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) fresh.forEach(report);
    });
  }

  Future<void> _menu(MemoryCardData card) async {
    final s = context.l10n;
    final picked = await showSettingsChoice(
      context,
      title: card.kind,
      choices: [s.memoryHide, s.memoryFewer],
      selected: -1,
    );
    if (picked == 0) widget.onHide(card);
    if (picked == 1) widget.onFewer(card);
  }

  @override
  Widget build(BuildContext context) {
    _report();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsetsDirectional.symmetric(horizontal: AppDimens.homeSide),
      // Large text makes every card as tall as the tallest.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppDimens.md,
          children: [
            for (final card in widget.cards)
              _MemoryCard(
                key: Key('memory_${card.memory.key}'),
                card: card,
                onTap: () => widget.onOpen(card),
                onLongPress: () => unawaited(_menu(card)),
                onHide: () => widget.onHide(card),
                onFewer: () => widget.onFewer(card),
              ),
          ],
        ),
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({
    required this.card,
    required this.onTap,
    required this.onLongPress,
    required this.onHide,
    required this.onFewer,
    super.key,
  });

  final MemoryCardData card;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onHide;
  final VoidCallback onFewer;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final radius = BorderRadius.circular(AppDimens.cardRadius);
    // A soft wash of the brand's own tints, under the glass.
    final tint = switch (card.memory.kind) {
      final k when k.wins => hk.goldTint,
      _ when card.record => hk.recordTint,
      _ => hk.oliveTint,
    };
    return Semantics(
      container: true,
      button: true,
      label: card.semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      customSemanticsActions: {
        CustomSemanticsAction(label: s.memoryHide): onHide,
        CustomSemanticsAction(label: s.memoryFewer): onFewer,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.memoryHeight),
          child: SizedBox(
            width: AppDimens.memoryWidth,
            child: GlassSurface(
              radius: radius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [tint, tint.withValues(alpha: 0)],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(AppDimens.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.kind,
                        style: AppTextStyles.homeSmall(
                          arabic: arabic,
                          weight: FontWeight.w600,
                        ).copyWith(color: scheme.onSurface),
                      ),
                      SizedBox(height: AppDimens.sm),
                      if (card.narrator ?? card.memory.person?.fullName
                          case final name?)
                        PersonAvatar(name: name, size: AppDimens.cardAvatar),
                      SizedBox(height: AppDimens.sm),
                      Text(
                        card.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.storyTitle(
                          arabic: arabic,
                        ).copyWith(color: scheme.onSurface),
                      ),
                      const Spacer(),
                      SizedBox(height: AppDimens.sm),
                      Align(
                        alignment: AlignmentDirectional.bottomEnd,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: card.record ? hk.record : hk.fill,
                          ),
                          child: SizedBox.square(
                            dimension: AppDimens.stripPlay,
                            child: Icon(
                              card.record
                                  ? AdaptiveIcons.record(context)
                                  : AdaptiveIcons.play(context),
                              size: AppDimens.iconSm,
                              color: card.record ? hk.onRecord : hk.onFill,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
