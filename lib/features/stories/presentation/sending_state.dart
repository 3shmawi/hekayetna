import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/foundation.dart';

/// What a screen shows for a story's send, or null when there is none.
CardSending? cardSending(TransferState? state, VoidCallback onRetry) =>
    switch (state?.stage) {
      null => null,
      TransferStage.queued ||
      TransferStage.compressing ||
      TransferStage.ready => const CardSending(SendingPhase.preparing),
      TransferStage.uploading ||
      TransferStage.uploaded ||
      TransferStage.savingRow => CardSending(
        SendingPhase.sending,
        progress: state!.progress,
      ),
      TransferStage.waitingNetwork => const CardSending(SendingPhase.waiting),
      TransferStage.failed => CardSending(
        SendingPhase.failed,
        onRetry: onRetry,
      ),
      TransferStage.done => const CardSending(SendingPhase.sent),
    };
