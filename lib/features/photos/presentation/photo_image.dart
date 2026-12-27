import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The picture of a photo. Demo mode keeps the picked local file path; live
/// mode mints a short-lived signed URL. Never a placeholder that fakes content.
class PhotoImage extends ConsumerWidget {
  const PhotoImage({required this.photo, this.fit = BoxFit.cover, super.key});
  final Photo photo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(isDemoModeProvider);
    if (demo) {
      // dart:io File is unsupported on web preview builds: show the plain
      // sample frame there instead of throwing before errorBuilder can run.
      if (kIsWeb) {
        // A real URL (the bundled synthetic fixture) renders for real, so
        // review builds verify image display; anything else gets the frame.
        if (photo.imagePath.startsWith('http')) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.radiusSm),
            child: Image.network(
              photo.imagePath,
              fit: fit,
              errorBuilder: (context, error, stack) =>
                  ColoredBox(color: context.hk.sand),
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppDimens.radiusSm),
          child: ColoredBox(
            color: context.hk.sand,
            child: Center(
              child: Icon(
                AdaptiveIcons.photo(context),
                color: context.hk.inkSoft,
              ),
            ),
          ),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.radiusSm),
        child: Image.file(
          File(photo.imagePath),
          fit: fit,
          errorBuilder: (context, error, stack) =>
              ColoredBox(color: context.hk.sand),
        ),
      );
    }
    return FutureBuilder<String>(
      future: ref
          .read(photoRepositoryProvider)
          .createImageUrl(photo.imagePath)
          .unwrap(),
      builder: (context, snap) {
        final url = snap.data;
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppDimens.radiusSm),
          child: url == null
              ? ColoredBox(color: context.hk.sand)
              : Image.network(
                  url,
                  fit: fit,
                  errorBuilder: (context, error, stack) =>
                      ColoredBox(color: context.hk.sand),
                ),
        );
      },
    );
  }
}
