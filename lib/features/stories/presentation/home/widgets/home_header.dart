import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Home's header: the app icon, "Hekayetna" with the family name under it,
/// and the 48 "Add family members" button at the end.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.familyName,
    required this.isSoloFamily,
    required this.onInvite,
    super.key,
  });

  final String familyName;

  /// Only one member: the button is filled and pulses until someone joins.
  final bool isSoloFamily;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppDimens.homeIconRadius);
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: dark ? Border.all(color: context.hk.line) : null,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: ExcludeSemantics(
              child: Image.asset(
                'assets/branding/icon.png',
                width: AppDimens.homeIcon,
                height: AppDimens.homeIcon,
                cacheWidth: 132,
              ),
            ),
          ),
        ),
        SizedBox(width: AppDimens.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.homeAppName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.appName(
                  arabic: arabic,
                ).copyWith(color: scheme.onSurface),
              ),
              if (familyName.isNotEmpty)
                Text(
                  familyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.homeSmall(
                    arabic: arabic,
                  ).copyWith(color: context.hk.inkSoft),
                ),
            ],
          ),
        ),
        SizedBox(width: AppDimens.md),
        AddFamilyButton(pulsing: isSoloFamily, onTap: onInvite),
      ],
    );
  }
}

/// The 48 add-family button. [pulsing] fills it olive and sends two soft
/// rings out every 2 s (none with Reduce Motion); otherwise it is outlined.
class AddFamilyButton extends StatefulWidget {
  const AddFamilyButton({
    required this.pulsing,
    required this.onTap,
    super.key,
  });

  final bool pulsing;
  final VoidCallback onTap;

  @override
  State<AddFamilyButton> createState() => _AddFamilyButtonState();
}

class _AddFamilyButtonState extends State<AddFamilyButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AddFamilyButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.pulsing && !AppMotion.reduced(context);
    if (run && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!run && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final size = AppDimens.addFamily;
    final running = widget.pulsing && !AppMotion.reduced(context);
    final solo = widget.pulsing;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (running)
            for (final delay in const [0.0, 0.5])
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, _) {
                        final t = (_pulse.value + delay) % 1;
                        return Opacity(
                          opacity: 0.55 * (1 - t),
                          child: Transform.scale(
                            scale: 1 + 0.75 * t,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: hk.oliveTint,
                                border: Border.all(
                                  color: scheme.primary,
                                  width: AppDimens.cardRing,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
          Semantics(
            button: true,
            label: context.l10n.homeAddFamily,
            onTap: widget.onTap,
            excludeSemantics: true,
            child: AppPressable(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(size),
              color: solo ? scheme.primary : scheme.surface,
              border: solo ? null : BorderSide(color: hk.line),
              child: SizedBox.square(
                dimension: size,
                child: Icon(
                  AdaptiveIcons.familyAdd(context),
                  size: AppDimens.iconMd,
                  color: solo ? scheme.onPrimary : scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
