import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The bar shows while a story is loaded and its own page is not open.
bool shouldShowMiniPlayer({
  required String? storyId,
  required String location,
}) => storyId != null && location != AppRoutes.storyDetail(storyId);

/// A compact bar above the tab bar while a story plays and its page is not
/// open: title, play/pause and progress. Tapping it returns to the story.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    required this.title,
    required this.isPlaying,
    required this.progress,
    required this.onToggle,
    required this.onOpen,
    this.isLoading = false,
    this.glass = false,
    super.key,
  });

  final String title;
  final bool isPlaying;
  final bool isLoading;

  /// 0 to 1.
  final double progress;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  /// The Home v2 look: a glass capsule (the shell sizes it to the floating
  /// tab bar's width). Off: the flat bar of the old shell.
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = context.l10n;
    final bar = Material(
      color: glass ? Colors.transparent : scheme.surface,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: scheme.outlineVariant,
            ),
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: AppDimens.lg,
                end: AppDimens.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label,
                    ),
                  ),
                  IconButton(
                    tooltip: isLoading
                        ? s.loading
                        : (isPlaying ? s.storyPause : s.storyPlay),
                    constraints: BoxConstraints.tightFor(
                      width: AppDimens.targetMin,
                      height: AppDimens.targetMin,
                    ),
                    onPressed: onToggle,
                    icon: PlayPauseIcon(playing: isPlaying, loading: isLoading),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (!glass) return bar;
    return GlassSurface(
      kind: GlassKind.bar,
      radius: BorderRadius.circular(AppDimens.miniPlayerRadius),
      child: bar,
    );
  }
}
