import 'dart:ui' show ImageFilter;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:family_stories/core/ui/app_header.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:flutter/material.dart';

export 'package:family_stories/core/theme/app_motion.dart';
export 'package:family_stories/core/ui/app_button.dart';
export 'package:family_stories/core/ui/app_chip.dart';
export 'package:family_stories/core/ui/app_circle_button.dart';
export 'package:family_stories/core/ui/app_glass.dart';
export 'package:family_stories/core/ui/app_header.dart';
export 'package:family_stories/core/ui/app_list.dart';
export 'package:family_stories/core/ui/app_pressable.dart';
export 'package:family_stories/core/ui/app_search_field.dart';
export 'package:family_stories/core/ui/app_section_label.dart';
export 'package:family_stories/core/ui/app_select.dart';
export 'package:family_stories/core/ui/app_tab_bar.dart';
export 'package:family_stories/core/ui/app_tag.dart';
export 'package:family_stories/core/ui/app_text_field.dart';
export 'package:family_stories/core/ui/audio_player_card.dart';
export 'package:family_stories/core/ui/card_enter.dart';
export 'package:family_stories/core/ui/consequence_box.dart';
export 'package:family_stories/core/ui/dashed_circle.dart';
export 'package:family_stories/core/ui/fade_slide_in.dart';
export 'package:family_stories/core/ui/floating_tab_bar.dart';
export 'package:family_stories/core/ui/home_story_card.dart';
export 'package:family_stories/core/ui/localized_digits.dart';
export 'package:family_stories/core/ui/people_line.dart';
export 'package:family_stories/core/ui/person_avatar.dart';
export 'package:family_stories/core/ui/play_pause_icon.dart';
export 'package:family_stories/core/ui/record_button.dart';
export 'package:family_stories/core/ui/sending_line.dart';
export 'package:family_stories/core/ui/skeleton_card.dart';
export 'package:family_stories/core/ui/story_card.dart';
export 'package:family_stories/core/ui/story_player.dart';
export 'package:family_stories/core/ui/visibility_picker.dart';
export 'package:family_stories/core/ui/voice_strip.dart';
export 'package:family_stories/core/ui/wave_bars.dart';

/// The app's UI style: adaptive (Material on Android, Cupertino touches on
/// iOS). Screens use these wrappers, never a style-specific widget, so the
/// whole app can switch style (e.g. to Liquid Glass) in this one file.
abstract final class AppUi {
  static const style = 'adaptive';

  static Future<void> initialize() async {}

  static Widget wrap(Widget app) => app;

  /// Tests render the same widgets.
  static Widget testWrap(Widget child) => child;
}

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    this.title,
    this.actions = const [],
    this.leading,
    this.bottom,
    this.background,
    this.liftBottomOverKeyboard = false,
    this.titleWidget,
    this.showBack = true,
    this.brand = false,
    super.key,
  });

  final String? title;

  /// Takes the title's place in the header (e.g. the search field).
  final Widget? titleWidget;

  /// Off when the page has its own way out (Search's Cancel). The system
  /// back gesture and button still work.
  final bool showBack;

  /// Home's soft gradient behind the header and body, not plain sand.
  final bool brand;
  final List<Widget> actions;
  final Widget? leading;
  final Widget body;

  /// A sticky area pinned above the safe area (e.g. the screen's one
  /// primary button, per the Design System).
  final Widget? bottom;

  /// Defaults to the sand scaffold background.
  final Color? background;

  /// [bottom] now always stays above the on-screen keyboard on both
  /// platforms; kept so existing call sites compile.
  final bool liftBottomOverKeyboard;

  @override
  Widget build(BuildContext context) {
    final background = brand
        ? Colors.transparent
        : this.background ?? context.hk.sand;
    final route = ModalRoute.of(context);
    // A page pushed on a stack gets the back button; a sheet or dialog that
    // hosts a scaffold does not.
    final pushed = route is PageRoute && route.canPop;
    final hasHeader =
        title != null ||
        titleWidget != null ||
        leading != null ||
        actions.isNotEmpty ||
        pushed;
    // One header on both platforms (Design System `.top`). The iOS edge
    // swipe comes from the page route, not from the bar.
    final scaffold = Scaffold(
      backgroundColor: background,
      // Keeps the body above the keyboard on both platforms. The Scaffold is
      // also the Material ancestor that text fields, list tiles and ink
      // wells need (without it sign-in threw "No Material widget found").
      resizeToAvoidBottomInset: true,
      body: Column(
        children: [
          if (hasHeader)
            AppHeader(
              pushed: pushed && showBack,
              title: title,
              titleWidget: titleWidget,
              leading: leading,
              actions: actions,
              background: background,
            ),
          Expanded(
            child: SafeArea(
              top: !hasHeader,
              child: Column(
                children: [
                  Expanded(child: body),
                  if (bottom != null)
                    Padding(
                      padding: EdgeInsets.all(AppDimens.lg),
                      child: bottom,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (!brand) return scaffold;
    return Material(
      type: MaterialType.transparency,
      child: BrandBackground(child: scaffold),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.onTap, super.key});

  final Widget child;

  /// Makes the whole card tappable, with press feedback.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    if (onTap == null) return Card(child: child);
    return AppPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      color: Theme.of(context).colorScheme.surface,
      border: BorderSide(color: context.hk.line),
      child: child,
    );
  }
}

/// An icon button with a tooltip (also its accessibility label).
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.iconSize,
    super.key,
  });

  /// Defaults to the Design System `ink`.
  final Color? color;

  /// Defaults to the theme's icon size (24).
  final double? iconSize;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: iconSize),
      color: color ?? Theme.of(context).colorScheme.onSurface,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(AppDimens.targetMin),
        splashFactory: context.isCupertino ? NoSplash.splashFactory : null,
      ),
    );
  }
}

/// Opens a bottom sheet with a grab handle; [builder]'s content scrolls
/// when it's taller than the screen allows. Drag it down or tap outside to
/// close. Returns what the sheet pops with.
///
/// The sheet is always a route on the root navigator, so it covers the tab
/// bar and the mini player, and its content stays above the home indicator.
/// Pop it with the sheet's own context (the one [builder] gets, or one below
/// it), never the page's.
///
/// [handleInside] gives the sheet the artboard Family `.sheet` look: a solid
/// `surface` (no blur), a 28 top radius, the scrim behind it and a 40x5
/// `line` grab handle on the sheet itself. The default leaves the handle to
/// the modal, which paints it on the transparent area above a glass sheet;
/// that suits sheets that bring their own full-height scaffold.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool handleInside = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final radius = Radius.circular(
    handleInside ? AppDimens.radiusSheet : AppDimens.radiusLg,
  );
  final dark = scheme.brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    // `--scrim`: 40% in light, 60% in dark.
    barrierColor: handleInside
        ? scheme.scrim.withValues(alpha: dark ? 0.6 : 0.4)
        : null,
    isScrollControlled: true,
    // Above the floating tab bar and mini player, never under them.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: !handleInside,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * AppDimens.sheetMaxShare,
    ),
    // Subtle glass: the sheet blurs what is behind it; its own surface
    // stays readable. Solid sheets for long text stay as they are.
    builder: (sheetContext) => ClipRRect(
      borderRadius: BorderRadius.only(topLeft: radius, topRight: radius),
      child: handleInside
          ? Material(
              color: scheme.surface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: AppDimens.sheetGrabWidth,
                    height: AppDimens.grabHeight,
                    margin: EdgeInsets.only(
                      top: AppDimens.gap10,
                      bottom: AppDimens.lg,
                    ),
                    decoration: BoxDecoration(
                      color: sheetContext.hk.line,
                      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                    ),
                  ),
                  Flexible(
                    child: SafeArea(top: false, child: builder(sheetContext)),
                  ),
                ],
              ),
            )
          : BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: AppDimens.glassBlur,
                sigmaY: AppDimens.glassBlur,
              ),
              // Material (not ColoredBox) so ListTiles inside paint their ink.
              child: Material(
                color: scheme.surface.withValues(
                  alpha: AppDimens.sheetGlassOpacity,
                ),
                child: SafeArea(top: false, child: builder(sheetContext)),
              ),
            ),
    ),
  );
}
