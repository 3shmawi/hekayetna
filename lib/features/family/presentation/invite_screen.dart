import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/config/env.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The family (null when there is none) and whether the viewer owns it.
typedef _InviteData = ({FamilySpace? space, bool isOwner});

/// Loads the family and who the viewer is, once, then shows [InvitePage].
/// While it can't, it says why, with a way out.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({this.from = 'unknown', super.key});

  final String from;

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  late Future<Result<_InviteData>> _data = _load();

  Future<Result<_InviteData>> _load() async {
    final repo = ref.read(familyRepositoryProvider);
    final myId = ref.read(currentUserIdProvider);
    switch (await repo.getMySpace()) {
      case Failed(:final failure):
        return Failed(failure);
      case Success(value: null):
        return const Success((space: null, isOwner: false));
      case Success(value: final space?):
        return switch (await repo.listMembers(space.id)) {
          Failed(:final failure) => Failed(failure),
          Success(:final value) => Success((
            space: space,
            isOwner: value.any((m) => m.userId == myId && m.isOwner),
          )),
        };
    }
  }

  void _retry() => setState(() {
    _data = _load();
  });

  Future<ShortInviteCode?> _rotate(String spaceId) async {
    final result = await ref
        .read(familyRepositoryProvider)
        .rotateInviteCode(spaceId);
    if (result case Success(:final value)) {
      final next = InviteCode.parse(value);
      if (next is ShortInviteCode) return next;
    }
    return null;
  }

  /// The page's header over a state that is not the invite itself.
  Widget _shell(Widget body) =>
      AppScaffold(brand: true, title: context.l10n.inviteTitle, body: body);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<Result<_InviteData>>(
      future: _data,
      builder: (context, snap) {
        // After Retry the old answer is still there until the new one is.
        if (snap.connectionState != ConnectionState.done) {
          return _shell(const LoadingView(skeleton: SkeletonKind.row));
        }
        switch (snap.data) {
          case Success(value: (space: final space?, :final isOwner)):
            final code = InviteCode.parse(space.inviteShortCode);
            if (code is! ShortInviteCode) {
              return _shell(
                EmptyView(
                  message: l10n.inviteNoCode,
                  actionLabel: l10n.retry,
                  onAction: _retry,
                ),
              );
            }
            return InvitePage(
              webHost: Env.linkHost,
              familyName: space.name,
              shortCode: code,
              isOwner: isOwner,
              from: widget.from,
              onRotate: () => _rotate(space.id),
            );
          case Success():
            return _shell(
              EmptyView(
                message: l10n.inviteNoFamily,
                actionLabel: l10n.joinOpenFamily,
                onAction: () => context.go(AppRoutes.family),
              ),
            );
          case Failed(:final failure):
            return _shell(ErrorView(failure: failure, onRetry: _retry));
          case null:
            return _shell(
              ErrorView(
                failure: AppFailure.from(snap.error ?? 'invite'),
                onRetry: _retry,
              ),
            );
        }
      },
    );
  }
}
