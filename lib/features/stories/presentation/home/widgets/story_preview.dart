import 'dart:ui' show ImageFilter;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// What the preview's menu can do with a story.
enum StoryMenuActionV2 {
  play,
  open,
  keep,
  removeFromPhone,
  whoCanListen,
  shareFamily,
  inviteToHear,
}

/// What the preview shows about the story: plain, already formatted text.
class StoryPreviewData {
  const StoryPreviewData({
    required this.narratorName,
    required this.details,
    required this.title,
    required this.people,
    required this.isCreator,
    this.canKeep = false,
    this.canRemove = false,
    this.canInviteToHear = false,
  });

  /// "Invite someone to hear this" (spec 16): creator only, when the member
  /// can invite.
  final bool canInviteToHear;

  /// "Keep on this phone" / "Remove from this phone" (spec 14).
  final bool canKeep;
  final bool canRemove;

  final String narratorName;

  /// "Today · Ramadan · 12:04".
  final String details;
  final String title;
  final List<CardPerson> people;

  /// The creator also gets "Who can listen" and "Share with family".
  final bool isCreator;
}

/// Opens the story preview (spec 11, section 3): the screen blurs and dims,
/// the card lifts with every detail and a glass menu sits under it, start
/// aligned. Tapping outside closes it and returns null; otherwise the chosen
/// [StoryMenuActionV2].
Future<StoryMenuActionV2?> showStoryPreview(
  BuildContext context,
  StoryPreviewData data,
) {
  final total = AppMotion.menuDelay + AppMotion.menu;
  return showGeneralDialog<StoryMenuActionV2>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: AppMotion.reduced(context)
        ? AppMotion.fadeIn
        : (total > AppMotion.previewLift ? total : AppMotion.previewLift),
    pageBuilder: (context, animation, _) =>
        _PreviewPage(data: data, animation: animation),
  );
}

class _PreviewPage extends StatelessWidget {
  const _PreviewPage({required this.data, required this.animation});

  final StoryPreviewData data;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final total = (AppMotion.menuDelay + AppMotion.menu).inMilliseconds;
    final lift = AppMotion.previewLift.inMilliseconds;
    final span = reduced ? 1 : (total > lift ? total : lift);
    final cardEnd = reduced ? 1.0 : lift / span;
    final menuStart = reduced ? 0.0 : AppMotion.menuDelay.inMilliseconds / span;
    final card = CurvedAnimation(
      parent: animation,
      curve: Interval(0, cardEnd, curve: AppMotion.ease),
    );
    final menu = CurvedAnimation(
      parent: animation,
      curve: Interval(menuStart, 1, curve: AppMotion.ease),
    );
    // Scrim: black 18 % light / 45 % dark, blur 18.
    final scrim = AppGlass.scrim(context);
    // A general dialog has no Material: without one the texts get the
    // debug style with yellow underlines.
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: FadeTransition(
                opacity: animation,
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: AppDimens.previewBlur,
                    sigmaY: AppDimens.previewBlur,
                  ),
                  child: ColoredBox(color: scrim),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppDimens.homeSide,
                AppDimens.previewTop,
                AppDimens.homeSide,
                AppDimens.xl,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _lift(card, reduced, _PreviewCard(data: data)),
                    SizedBox(height: AppDimens.md),
                    _menu(menu, reduced, context),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lift(Animation<double> t, bool reduced, Widget child) {
    if (reduced) return FadeTransition(opacity: t, child: child);
    final scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.02), weight: 60),
      TweenSequenceItem(tween: Tween(begin: 1.02, end: 1), weight: 40),
    ]).animate(t);
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1).animate(t),
      child: ScaleTransition(scale: scale, child: child),
    );
  }

  Widget _menu(Animation<double> t, bool reduced, BuildContext context) {
    final menu = _PreviewMenu(
      isCreator: data.isCreator,
      canKeep: data.canKeep,
      canRemove: data.canRemove,
      canInviteToHear: data.canInviteToHear,
      onChoose: (action) => Navigator.of(context).pop(action),
    );
    if (reduced) return FadeTransition(opacity: t, child: menu);
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(
        animation: t,
        child: menu,
        builder: (context, child) => Transform.scale(
          scale: 0.8 + 0.2 * t.value,
          alignment: AlignmentDirectional.topStart,
          child: child,
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.data});

  final StoryPreviewData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Semantics(
      container: true,
      label: data.title,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(AppDimens.lg),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppDimens.radiusLg),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: AppDimens.previewShadow,
              offset: Offset(0, AppDimens.previewShadow / 2.5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                PersonAvatar(
                  name: data.narratorName,
                  size: AppDimens.previewAvatar,
                ),
                SizedBox(width: AppDimens.cardGapH),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.narratorName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.narratorName(
                          arabic: arabic,
                        ).copyWith(color: scheme.onSurface),
                      ),
                      Text(
                        data.details,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.homeSmall(
                          arabic: arabic,
                        ).copyWith(color: context.hk.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.md),
            Text(
              data.title,
              style: AppTextStyles.storyTitle(
                arabic: arabic,
              ).copyWith(color: scheme.onSurface),
            ),
            if (data.people.isNotEmpty) ...[
              SizedBox(height: AppDimens.md),
              PersonChips(people: data.people, solid: true),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewMenu extends StatelessWidget {
  const _PreviewMenu({
    required this.isCreator,
    required this.canKeep,
    required this.canRemove,
    required this.canInviteToHear,
    required this.onChoose,
  });

  final bool isCreator;
  final bool canKeep;
  final bool canRemove;
  final bool canInviteToHear;
  final ValueChanged<StoryMenuActionV2> onChoose;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final menuGlass = AppGlass.menu(
      context,
      blurSigma: AppDimens.previewMenuBlur,
    );
    final lite = AppGlass.isLite(context);
    final items = [
      (StoryMenuActionV2.play, s.storyMenuPlay, AdaptiveIcons.play(context)),
      (StoryMenuActionV2.open, s.storyMenuOpen, AdaptiveIcons.forward(context)),
      if (canKeep)
        (StoryMenuActionV2.keep, s.keepOnPhone, AdaptiveIcons.onPhone(context)),
      if (canRemove)
        (
          StoryMenuActionV2.removeFromPhone,
          s.removeFromPhone,
          AdaptiveIcons.delete(context),
        ),
      if (isCreator) ...[
        (
          StoryMenuActionV2.whoCanListen,
          s.storyMenuWhoCanListen,
          AdaptiveIcons.lock(context),
        ),
        (
          StoryMenuActionV2.shareFamily,
          s.storyMenuShareFamily,
          AdaptiveIcons.share(context),
        ),
        if (canInviteToHear)
          (
            StoryMenuActionV2.inviteToHear,
            s.storyMenuInviteToHear,
            AdaptiveIcons.invite(context),
          ),
      ],
    ];
    final radius = BorderRadius.circular(AppDimens.menuRadius);
    final line = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.08);
    final rows = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (action, label, icon)) in items.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: line),
          _MenuRow(label: label, icon: icon, onTap: () => onChoose(action)),
        ],
      ],
    );
    return SizedBox(
      width: AppDimens.menuWidth,
      child: Semantics(
        container: true,
        child: lite
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: radius,
                  border: Border.all(color: context.hk.line),
                ),
                child: ClipRRect(borderRadius: radius, child: rows),
              )
            : ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: menuGlass.filter,
                  child: ColoredBox(color: menuGlass.fill, child: rows),
                ),
              ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: AppPressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.menuRow),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: AppDimens.lg),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.pillButton.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                Icon(icon, size: AppDimens.iconSm, color: scheme.onSurface),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
