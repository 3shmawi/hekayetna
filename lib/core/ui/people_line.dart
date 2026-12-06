import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// A person in a story: full name and the letter shown in their circle.
typedef CardPerson = (String name, String initial);

/// "With Sitto Fatma and 2 others" (or one or two names), in the story
/// card's people line and the preview.
String peopleSummary(BuildContext context, List<CardPerson> people) {
  if (people.isEmpty) return '';
  final locale = Localizations.localeOf(context);
  return context.l10n.storyCardWith(
    people.length,
    people.first.$1,
    people.length > 1 ? people[1].$1 : '',
    localizedDigits('${people.length - 1}', locale),
  );
}

Color _dotBackground(BuildContext context, int i) =>
    i.isOdd ? context.hk.sand : context.hk.oliveTint;

Color _dotForeground(BuildContext context, int i) =>
    i.isOdd ? context.hk.inkSoft : Theme.of(context).colorScheme.primary;

/// The people line of a story card: up to three overlapping 22 circles, a
/// "+N" circle, then the summary text on one line (12 px). The card makes
/// it a button when the text is cut.
class PeopleLine extends StatelessWidget {
  const PeopleLine({required this.people, this.onCutChanged, super.key});

  final List<CardPerson> people;

  /// Called after layout with whether the text is cut ("…"); the card turns
  /// the line into a button only then.
  final ValueChanged<bool>? onCutChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);
    final arabic = locale.languageCode == 'ar';
    final shown = people.length > 4 ? people.sublist(0, 3) : people;
    final extra = people.length - shown.length;
    final dot = AppDimens.personDot;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: AppDimens.personLineMin),
      child: Row(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: AppDimens.xs / 2),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, p) in shown.indexed)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: i == shown.length - 1 && extra == 0
                          ? 1
                          : (dot - AppDimens.personOverlap) / dot,
                      child: _Dot(
                        size: dot,
                        background: _dotBackground(context, i),
                        foreground: _dotForeground(context, i),
                        ring: scheme.surface,
                        text: p.$2,
                      ),
                    ),
                  if (extra > 0)
                    _Dot(
                      size: dot,
                      background: scheme.onSurface,
                      foreground: scheme.surface,
                      ring: scheme.surface,
                      text: localizedDigits('+$extra', locale),
                      wide: true,
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: AppDimens.sm),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final style = AppTextStyles.homeSmall(
                  arabic: arabic,
                ).copyWith(color: context.hk.inkSoft);
                final text = peopleSummary(context, people);
                final painter = TextPainter(
                  text: TextSpan(text: text, style: style),
                  maxLines: 1,
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout(maxWidth: c.maxWidth);
                final cut = painter.didExceedMaxLines;
                painter.dispose();
                onCutChanged?.call(cut);
                return Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.size,
    required this.background,
    required this.foreground,
    required this.ring,
    required this.text,
    this.wide = false,
  });

  final double size;
  final Color background;
  final Color foreground;
  final Color ring;
  final String text;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      padding: wide
          ? EdgeInsets.symmetric(horizontal: AppDimens.xs + 1)
          : EdgeInsets.zero,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: wide ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: wide ? BorderRadius.circular(size) : null,
        boxShadow: [BoxShadow(color: ring, spreadRadius: AppDimens.cardRing)],
      ),
      // A one-letter initial in a fixed 22 circle is decoration (the names
      // are in the text next to it), so it keeps its size at large text
      // instead of spilling out; "+N" grows with the pill.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: wide ? double.infinity : 1,
        child: Text(
          text,
          maxLines: 1,
          style: AppTextStyles.dotInitial(
            arabic: arabic,
          ).copyWith(color: foreground),
        ),
      ),
    );
  }
}

/// "In this story:" and a chip per person (22 circle and the full name),
/// shown when a card is open and in the preview. Names stay on one line
/// each and are cut with "…" when wider than the card.
class PersonChips extends StatelessWidget {
  const PersonChips({required this.people, this.solid = false, super.key});

  final List<CardPerson> people;

  /// A solid chip fill (the preview) instead of the glass strip tint.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final dark = scheme.brightness == Brightness.dark;
    final fill = solid
        ? context.hk.sand
        : scheme.onSurface.withValues(alpha: dark ? 0.06 : 0.045);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.l10n.storyCardInThisStory,
          style: AppTextStyles.homeSmall(
            arabic: arabic,
            weight: FontWeight.w600,
          ).copyWith(color: context.hk.inkSoft),
        ),
        SizedBox(height: AppDimens.sm),
        Wrap(
          spacing: AppDimens.sm - 2,
          runSpacing: AppDimens.sm - 2,
          children: [
            for (final (i, p) in people.indexed)
              Container(
                height: AppDimens.personChipHeight,
                padding: EdgeInsetsDirectional.only(
                  start: AppDimens.xs,
                  end: AppDimens.sm + 2,
                ),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: AppDimens.personDot,
                        height: AppDimens.personDot,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i.isOdd
                              ? scheme.surface
                              : context.hk.oliveTint,
                        ),
                        child: Text(
                          p.$2,
                          style: AppTextStyles.dotInitial(arabic: arabic)
                              .copyWith(
                                color: i.isOdd
                                    ? context.hk.inkSoft
                                    : scheme.primary,
                              ),
                        ),
                      ),
                    ),
                    SizedBox(width: AppDimens.sm - 2),
                    Flexible(
                      child: Text(
                        p.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.homeSmall(
                          arabic: arabic,
                        ).copyWith(color: scheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
