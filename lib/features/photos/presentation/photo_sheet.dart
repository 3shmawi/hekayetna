import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/presentation/photo_image.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/presentation/report_sheet.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The big photo. True when it was deleted.
Future<bool> showPhotoSheet(
  BuildContext context, {
  required Photo photo,
}) async {
  final deleted = await showAppSheet<bool>(
    context,
    handleInside: true,
    builder: (_) => PhotoSheet(photo: photo),
  );
  return deleted ?? false;
}

class PhotoSheet extends ConsumerStatefulWidget {
  const PhotoSheet({required this.photo, super.key});

  final Photo photo;

  @override
  ConsumerState<PhotoSheet> createState() => _PhotoSheetState();
}

class _PhotoSheetState extends ConsumerState<PhotoSheet> {
  var _busy = false;

  Future<void> _delete() async {
    final s = context.l10n;
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(s.photoDeleteTitle),
        content: Text(s.photoDeleteBody),
        actions: [
          AdaptiveDialogAction(
            key: const Key('photo_delete_cancel'),
            isDefault: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel),
          ),
          AdaptiveDialogAction(
            key: const Key('photo_delete_confirm'),
            isDestructive: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.photoDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final container = ProviderScope.containerOf(context);
    final show = appMessenger(context);
    final result = await ref
        .read(photoRepositoryProvider)
        .deletePhoto(widget.photo);
    switch (result) {
      case Success():
        unawaited(Analytics.capture('photo_deleted'));
        container.invalidate(spacePhotosProvider);
        show(s.photoDeleted);
        if (mounted) Navigator.of(context).pop(true);
      case Failed(:final failure):
        show(failure.message(s));
        if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final mine = ref.watch(currentUserIdProvider) == photo.uploadedBy;
    return PhotoSheetView(
      image: PhotoImage(photo: photo, fit: BoxFit.contain),
      caption: photo.caption,
      mine: mine,
      busy: _busy,
      onDelete: () => unawaited(_delete()),
      onReport: () => unawaited(
        showReportSheet(
          context,
          ref,
          target: ReportTarget.photo,
          targetId: photo.id,
        ),
      ),
    );
  }
}

/// One photo, its caption, and what this member may do with it: delete their
/// own, report someone else's.
class PhotoSheetView extends StatelessWidget {
  const PhotoSheetView({
    required this.image,
    required this.mine,
    required this.onDelete,
    required this.onReport,
    this.caption,
    this.busy = false,
    super.key,
  });

  final Widget image;
  final String? caption;
  final bool mine;
  final bool busy;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            image: true,
            label: caption ?? s.photos,
            child: AspectRatio(aspectRatio: 1, child: image),
          ),
          if (caption case final text?) ...[
            SizedBox(height: AppDimens.md),
            Text(
              text,
              style: AppTextStyles.body.copyWith(color: scheme.onSurface),
            ),
          ],
          SizedBox(height: AppDimens.lg),
          if (mine)
            AppButton.destructive(
              key: const Key('photo_delete'),
              label: s.photoDelete,
              busy: busy,
              onPressed: busy ? null : onDelete,
            )
          else
            AppButton.text(
              key: const Key('photo_report'),
              label: s.report,
              icon: AdaptiveIcons.report(context),
              expand: true,
              onPressed: onReport,
            ),
        ],
      ),
    );
  }
}
