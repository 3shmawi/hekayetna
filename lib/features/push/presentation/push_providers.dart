import 'package:family_stories/core/push/push_client.dart';
import 'package:family_stories/features/push/data/push_flag.dart';
import 'package:family_stories/features/push/data/push_service.dart';
import 'package:family_stories/features/push/data/push_tokens_remote.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The one place to plug the real push service in (docs/release.md → "Push
/// notifications"). Tests use a fake.
final pushClientProvider = Provider<PushClient>((ref) => const NoPushClient());

final pushTokensRemoteProvider = Provider<PushTokensRemote>(
  (ref) => const SupabasePushTokensRemote(),
);

final pushServiceProvider = Provider<PushService>(
  (ref) => PushService(
    client: ref.watch(pushClientProvider),
    remote: ref.watch(pushTokensRemoteProvider),
    platform: switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    },
  ),
);

/// Whether push is really there: a push service on this build and the flag
/// on. Without a push service the flag is not even read.
final pushAvailableProvider = Provider<bool>(
  (ref) =>
      ref.watch(pushClientProvider).isAvailable &&
      (ref.watch(pushEnabledProvider).value ?? false),
);

/// Bumped when the system's permission question was answered.
final notificationPermissionProvider =
    NotifierProvider<NotificationPermission, int>(NotificationPermission.new);

class NotificationPermission extends Notifier<int> {
  @override
  int build() => 0;

  void changed() => state++;
}
