import 'dart:async';

import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/export/data/export_flag.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/export/presentation/export_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings › Download our stories (spec 18).
class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  var _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(exportControllerProvider.notifier).checkFile();
    });
  }

  Future<void> _start() async {
    if (_asking) return;
    _asking = true;
    try {
      final controller = ref.read(exportControllerProvider.notifier);
      final bytes = await controller.mobileBytesToAsk();
      if (!mounted) return;
      var allowMobile = false;
      if (bytes != null) {
        allowMobile = await confirmMobileData(context, bytes);
        if (!allowMobile || !mounted) return;
      }
      unawaited(controller.start(context.l10n, allowMobile: allowMobile));
    } finally {
      _asking = false;
    }
  }

  /// Where the iPad's share sheet points: the page itself.
  Rect? _origin() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(exportArchiveEnabledProvider);
    if (enabled.value != true) {
      return const Scaffold(body: LoadingView());
    }
    final controller = ref.read(exportControllerProvider.notifier);
    // The share sheet opens by itself, only if the member is still here.
    ref.listen(exportControllerProvider, (previous, next) {
      if (previous is ExportRunning &&
          next is ExportReady &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          // Not while another tab is open (the page stays in its own).
          TickerMode.valuesOf(context).enabled) {
        unawaited(controller.share(_origin()));
      }
    });
    return ExportView(
      plan: ref.watch(exportPlanProvider),
      state: ref.watch(exportControllerProvider),
      offline: ref.watch(onlineProvider).value == false,
      onStart: () => unawaited(_start()),
      onCancel: () => unawaited(controller.cancel()),
      onShare: () => unawaited(controller.share(_origin())),
      onNew: controller.reset,
      onRetry: () => ref.invalidate(exportPlanProvider),
    );
  }
}
