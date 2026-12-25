import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cleans exported files (spec 18): old ones at app start, all of them when
/// nobody is signed in, and at sign-out and account deletion.
class ExportHousekeeping extends ConsumerStatefulWidget {
  const ExportHousekeeping({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ExportHousekeeping> createState() => _ExportHousekeepingState();
}

class _ExportHousekeepingState extends ConsumerState<ExportHousekeeping> {
  @override
  void initState() {
    super.initState();
    final files = ref.read(exportFilesProvider);
    unawaited(
      _quietly(
        ref.read(currentUserIdProvider) == null ? files.wipe : files.purgeStale,
      ),
    );
  }

  static Future<void> _quietly(Future<void> Function() clean) async {
    try {
      await clean();
    } on Object {
      // No cache directory (tests, desktop): nothing was exported there.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentUserIdProvider, (previous, next) {
      if (previous == null || previous == next) return;
      ref.read(exportControllerProvider.notifier).reset();
      unawaited(_quietly(ref.read(exportFilesProvider).wipe));
    });
    return widget.child;
  }
}
