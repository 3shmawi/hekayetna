import 'dart:ui' show ImageFilter;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_header.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:flutter/material.dart';

export 'package:family_stories/core/theme/app_motion.dart';
export 'package:family_stories/core/ui/app_button.dart';
export 'package:family_stories/core/ui/app_chip.dart';
export 'package:family_stories/core/ui/app_header.dart';
export 'package:family_stories/core/ui/app_list.dart';
export 'package:family_stories/core/ui/app_pressable.dart';
export 'package:family_stories/core/ui/app_section_label.dart';
export 'package:family_stories/core/ui/app_select.dart';
export 'package:family_stories/core/ui/app_tab_bar.dart';
export 'package:family_stories/core/ui/app_tag.dart';
export 'package:family_stories/core/ui/app_text_field.dart';
export 'package:family_stories/core/ui/audio_player_card.dart';
export 'package:family_stories/core/ui/consequence_box.dart';
export 'package:family_stories/core/ui/fade_slide_in.dart';
export 'package:family_stories/core/ui/person_avatar.dart';
export 'package:family_stories/core/ui/play_pause_icon.dart';
export 'package:family_stories/core/ui/record_button.dart';
export 'package:family_stories/core/ui/skeleton_card.dart';
export 'package:family_stories/core/ui/story_card.dart';
export 'package:family_stories/core/ui/visibility_picker.dart';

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
    super.key,
  });

  final String? title;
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
    final background = this.background ?? context.hk.sand;
    final route = ModalRoute.of(context);
    // A page pushed on a stack gets the back button; a sheet or dialog that
    // hosts a scaffold does not.
    final pushed = route is PageRoute && route.canPop;
    final hasHeader =
        title != null || leading != null || actions.isNotEmpty || pushed;
    // One header on both platforms (Design System `.top`). The iOS edge
    // swipe comes from the page route, not from the bar.
    return Scaffold(
      backgroundColor: background,
      // Keeps the body above the keyboard on both platforms. The Scaffold is
      // also the Material ancestor that text fields, list tiles and ink
      // wells need (without it sign-in threw "No Material widget found").
      resizeToAvoidBottomInset: true,
      body: Column(
        children: [
          if (hasHeader)
            AppHeader(
              pushed: pushed,
              title: title,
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
    super.key,
  });

  /// Defaults to the Design System `ink`.
  final Color? color;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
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
/// [handleInside] draws the grab handle on the sheet's own surface. The
/// default leaves it to the modal, which paints it on the transparent area
/// above the sheet; that suits sheets that bring their own full-height
/// scaffold, and looks detached on a plain content sheet.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool handleInside = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final radius = Radius.circular(AppDimens.radiusLg);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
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
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppDimens.glassBlur,
          sigmaY: AppDimens.glassBlur,
        ),
        // Material (not ColoredBox) so ListTiles inside paint their ink.
        child: Material(
          color: scheme.surface.withValues(alpha: AppDimens.sheetGlassOpacity),
          child: handleInside
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 32,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 12),
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Flexible(child: builder(sheetContext)),
                  ],
                )
              : builder(sheetContext),
        ),
      ),
    ),
  );
}
