import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

/// The Home story card (spec 11, section 3): glass, radius 20. Top row with
/// the narrator, "New" chip and the ⋯ button; one-line title; voice strip;
/// people line. A cut title or people line is a button that opens the card
/// to the full title and a chip per person (no arrow); uncut ones are plain
/// text. Long press and ⋯ ask the page for the preview.
class HomeStoryCard extends StatefulWidget {
  const HomeStoryCard({
    required this.title,
    required this.narratorName,
    required this.subtitle,
    required this.durationSeconds,
    required this.heights,
    required this.people,
    required this.onPlay,
    required this.onOpen,
    required this.onMore,
    required this.onLongPress,
    this.position,
    this.progress,
    this.isNew = false,
    this.isPlaying = false,
    this.isLoading = false,
    this.onExpandedChanged,
    this.sending,
    this.onPhone = false,
    this.audience,
    super.key,
  });

  /// Who can hear it, as a small icon after [subtitle]; only set on the
  /// member's own stories (spec 16).
  final StoryVisibility? audience;

  final String title;
  final String narratorName;

  /// "Today · Ramadan" (when, then topic), already built.
  final String subtitle;
  final int durationSeconds;

  /// Where playback is, and how much has been heard (see [VoiceStrip]).
  final Duration? position;
  final double? progress;

  /// Voice strip bar heights, 0 to 1.
  final List<double> heights;
  final List<CardPerson> people;
  final bool isNew;
  final bool isPlaying;
  final bool isLoading;
  final VoidCallback onPlay;

  /// Tap on the card body outside the title, people line and strip.
  final VoidCallback onOpen;

  /// The ⋯ button.
  final VoidCallback onMore;
  final VoidCallback onLongPress;
  final ValueChanged<bool>? onExpandedChanged;

  /// Set while the story is being sent (spec 13).
  final CardSending? sending;

  /// Its audio is on this phone (spec 14).
  final bool onPhone;

  @override
  State<HomeStoryCard> createState() => _HomeStoryCardState();
}

class _HomeStoryCardState extends State<HomeStoryCard> {
  var _expanded = false;
  var _titleCut = false;
  var _narratorCut = false;
  var _peopleCut = false;

  bool get _canExpand => _titleCut || _narratorCut || _peopleCut;

  void _toggle() {
    if (!_canExpand) return;
    setState(() => _expanded = !_expanded);
    widget.onExpandedChanged?.call(_expanded);
  }

  void _longPress() {
    unawaited(HapticFeedback.mediumImpact());
    widget.onLongPress();
  }

  void _report(bool title, bool narrator) {
    if (title == _titleCut && narrator == _narratorCut) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _titleCut = title;
          _narratorCut = narrator;
        });
      }
    });
  }

  void _reportPeople(bool cut) {
    if (cut == _peopleCut) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _peopleCut = cut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final radius = BorderRadius.circular(AppDimens.cardRadius);
    final open = _expanded && _canExpand;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: s.storyMenuPlay): widget.onPlay,
        CustomSemanticsAction(label: s.storyMenuOpen): widget.onOpen,
        CustomSemanticsAction(label: s.storyCardMore): widget.onMore,
      },
      child: GlassSurface(
        radius: radius,
        child: Stack(
          children: [
            AppPressable(
              onTap: widget.onOpen,
              onLongPress: _longPress,
              borderRadius: radius,
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: AppDimens.cardPadH,
                  vertical: AppDimens.cardPadV,
                ),
                child: LayoutBuilder(
                  builder: (context, c) =>
                      _content(context, c.maxWidth, arabic, open),
                ),
              ),
            ),
            PositionedDirectional(
              top: AppDimens.cardMoreTop,
              end: AppDimens.cardMoreEnd,
              child: AppIconButton(
                key: const Key('card_more'),
                icon: AdaptiveIcons.more(context),
                iconSize: AppDimens.iconSm,
                tooltip: s.storyCardMore,
                color: context.hk.inkSoft,
                onPressed: widget.onMore,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, double width, bool arabic, bool open) {
    final scheme = Theme.of(context).colorScheme;
    final titleStyle = AppTextStyles.storyTitle(
      arabic: arabic,
    ).copyWith(color: scheme.onSurface);
    final nameStyle = AppTextStyles.narratorName(
      arabic: arabic,
    ).copyWith(color: scheme.onSurface);
    final textWidth =
        width -
        AppDimens.cardAvatarColumn -
        AppDimens.cardGapH -
        AppDimens.cardMoreReserve;
    _report(
      _isCut(context, widget.title, titleStyle, width),
      _isCut(context, widget.narratorName, nameStyle, textWidth),
    );
    final button = _canExpand;
    final title = Text(
      widget.title,
      key: const Key('card_title'),
      maxLines: open ? null : 1,
      overflow: open ? TextOverflow.visible : TextOverflow.ellipsis,
      style: titleStyle,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _topRow(context, arabic, nameStyle),
        if (!button) SizedBox(height: AppDimens.cardGap),
        _Tappable(
          enabled: button,
          expanded: open,
          onTap: _toggle,
          child: _grow(
            context,
            Align(alignment: AlignmentDirectional.centerStart, child: title),
          ),
        ),
        if (!button) SizedBox(height: AppDimens.cardGap),
        VoiceStrip(
          durationSeconds: widget.durationSeconds,
          position: widget.position,
          progress: widget.progress,
          heights: widget.heights,
          isPlaying: widget.isPlaying,
          isLoading: widget.isLoading,
          onPlay: widget.onPlay,
          showRing: widget.sending?.hasRing ?? false,
          ring: widget.sending?.ring,
          onPhone: widget.onPhone,
        ),
        if (widget.sending case final sending?) ...[
          SizedBox(height: AppDimens.cardGap),
          SendingLine(sending: sending),
        ],
        if (widget.people.isNotEmpty) ...[
          if (!button) SizedBox(height: AppDimens.cardGap),
          _grow(
            context,
            AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fadeIn),
              child: open
                  ? Padding(
                      key: const Key('card_chips'),
                      padding: EdgeInsetsDirectional.only(
                        top: AppDimens.cardGap,
                      ),
                      child: PersonChips(people: widget.people),
                    )
                  : _Tappable(
                      key: const Key('card_people'),
                      enabled: button,
                      expanded: false,
                      onTap: _toggle,
                      child: PeopleLine(
                        people: widget.people,
                        onCutChanged: _reportPeople,
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }

  /// Animates the height change when the card opens or closes (280 ms). With
  /// Reduce Motion the change is instant and no animation object exists.
  Widget _grow(BuildContext context, Widget child) {
    if (AppMotion.reduced(context)) return child;
    return AnimatedSize(
      duration: AppMotion.expand,
      curve: AppMotion.ease,
      alignment: AlignmentDirectional.topStart,
      child: child,
    );
  }

  Widget _topRow(BuildContext context, bool arabic, TextStyle nameStyle) {
    return Row(
      children: [
        SizedBox(
          width: AppDimens.cardAvatarColumn,
          child: _Avatar(name: widget.narratorName, isNew: widget.isNew),
        ),
        SizedBox(width: AppDimens.cardGapH),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.narratorName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
              _subtitle(context, arabic),
            ],
          ),
        ),
        SizedBox(width: AppDimens.cardMoreReserve),
      ],
    );
  }

  Widget _subtitle(BuildContext context, bool arabic) {
    final color = context.hk.inkSoft;
    final text = Text(
      widget.subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.homeSmall(arabic: arabic).copyWith(color: color),
    );
    final audience = widget.audience;
    if (audience == null) return text;
    final s = context.l10n;
    final (icon, label) = switch (audience) {
      StoryVisibility.onlyMe => (
        AdaptiveIcons.lock(context),
        s.audienceOnlyYou,
      ),
      StoryVisibility.selectedPeople => (
        AdaptiveIcons.chosenPeople(context),
        s.audienceChosen,
      ),
      StoryVisibility.wholeFamily => (
        AdaptiveIcons.house(context),
        s.audienceFamily,
      ),
    };
    return Row(
      children: [
        Flexible(child: text),
        SizedBox(width: AppDimens.xs),
        // Scales with the text; smaller than its line, so no shift.
        Icon(
          icon,
          key: Key('card_audience_${audience.name}'),
          size: MediaQuery.textScalerOf(context).scale(AppDimens.iconAudience),
          color: color,
          semanticLabel: label,
        ),
      ],
    );
  }

  static bool _isCut(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    if (width <= 0) return false;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final cut = painter.didExceedMaxLines;
    painter.dispose();
    return cut;
  }
}

/// A region that is a button (with `expanded`) only while [enabled]; plain
/// content otherwise.
class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.enabled,
    required this.expanded,
    required this.onTap,
    required this.child,
    super.key,
  });

  final bool enabled;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Semantics(
      button: true,
      expanded: expanded,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.targetMin),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The 36 narrator avatar (olive ring when new) with the "New" chip on its
/// bottom edge.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.isNew});

  final String name;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ring = AppDimens.cardRing;
    final avatar = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: isNew
            ? [
                BoxShadow(color: scheme.surface, spreadRadius: ring),
                BoxShadow(color: scheme.primary, spreadRadius: ring * 2),
              ]
            : null,
      ),
      child: ExcludeSemantics(
        child: PersonAvatar(name: name, size: AppDimens.cardAvatar),
      ),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppDimens.xs + 2),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          avatar,
          if (isNew)
            PositionedDirectional(
              bottom: -AppDimens.newChipHeight / 2 - ring,
              child: const _NewChip(),
            ),
        ],
      ),
    );
  }
}

class _NewChip extends StatelessWidget {
  const _NewChip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final reduced = AppMotion.reduced(context);
    // Grows with large text instead of clipping it (AC-9).
    final chip = Container(
      constraints: BoxConstraints(minHeight: AppDimens.newChipHeight),
      padding: EdgeInsets.symmetric(horizontal: AppDimens.xs + 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        boxShadow: [
          BoxShadow(color: scheme.surface, spreadRadius: AppDimens.cardRing),
        ],
      ),
      child: Text(
        context.l10n.storyCardNew,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyles.homeSmall(
          arabic: arabic,
          weight: FontWeight.w600,
        ).copyWith(color: scheme.onPrimary, height: 1),
      ),
    );
    if (reduced) return chip;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.chipPop,
      curve: AppMotion.chipPopCurve,
      child: chip,
      builder: (context, t, child) => Opacity(
        opacity: (t * 3).clamp(0, 1),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
      ),
    );
  }
}
