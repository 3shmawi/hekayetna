import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Forgets the pending invites and the recent searches whenever nobody is
/// signed in (sign-out and account deletion included).
class ShareSearchPrivacy extends ConsumerStatefulWidget {
  const ShareSearchPrivacy({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ShareSearchPrivacy> createState() => _ShareSearchPrivacyState();
}

class _ShareSearchPrivacyState extends ConsumerState<ShareSearchPrivacy> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(currentUserIdProvider, (_, userId) {
      if (userId != null) return;
      unawaited(_forget());
      ref.invalidate(pendingInvitesProvider);
    }, fireImmediately: true);
  }

  Future<void> _forget() async {
    try {
      await RecentSearchesStore().clear();
      await ref.read(pendingInviteStoreProvider).clear();
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
