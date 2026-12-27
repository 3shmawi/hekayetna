import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// `/join/:code`: shows who you would join and asks before joining. The
/// code comes from a URL anyone can craft, so it is parsed first and junk
/// never reaches the backend.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({required this.rawCode, this.via, super.key});

  final String rawCode;

  /// How the invite arrived, for analytics: `paste` or `code` from the entry
  /// screen; anything else counts as a link.
  final String? via;

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  late final InviteCode? _code = InviteCode.parse(widget.rawCode);
  Future<FamilyPreview>? _preview;
  bool _busy = false;
  bool _failed = false;

  /// With `join_links` on, no connection is not an invalid invitation: it
  /// shows the error and Retry.
  AppFailure? _offline;

  void _load() {
    _preview = ref
        .read(familyRepositoryProvider)
        .previewFamily(_code!.value)
        .unwrap();
    unawaited(
      _preview!.then<void>(
        (_) {},
        onError: (Object error) {
          if (mounted) _onError(AppFailure.from(error));
        },
      ),
    );
  }

  void _onError(AppFailure failure) {
    final retryable = failure is NetworkFailure || failure is TimeoutFailure;
    if (PendingJoin.enabled && retryable) {
      setState(() => _offline = failure);
      return;
    }
    PendingJoin.clear();
    setState(() => _failed = true);
  }

  void _cancel() {
    PendingJoin.clear();
    context.go(AppRoutes.home);
  }

  @override
  void initState() {
    super.initState();
    PendingJoin.markOffered();
    if (_code != null) {
      unawaited(Analytics.capture('invite_opened', {'from': 'link'}));
      if (PendingJoin.enabled) {
        final via = widget.via;
        unawaited(
          Analytics.capture('join_opened', {
            'via': via == 'paste' || via == 'code' ? via! : 'link',
          }),
        );
      }
      _load();
      unawaited(Analytics.capture('join_previewed'));
    } else {
      unawaited(Analytics.capture('join_failed', {'reason': 'invalid'}));
    }
  }

  Future<void> _join() async {
    if (!await ensureTermsAccepted(context, ref) || !mounted) return;
    setState(() => _busy = true);
    final r = await ref
        .read(currentSpaceProvider.notifier)
        .joinSpace(_code!.value);
    if (!mounted) return;
    switch (r) {
      case Success():
        PendingJoin.clear();
        unawaited(Analytics.capture('join_completed'));
        context.go(AppRoutes.family);
      case Failed(:final failure):
        unawaited(Analytics.capture('join_failed', {'reason': 'rejected'}));
        setState(() => _busy = false);
        _onError(failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return AppScaffold(
      title: _code == null || _failed
          ? l10n.joinInvalidTitle
          : l10n.joinConfirmTitle,
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(AppDimens.xl),
          child: _code == null || _failed
              ? _Message(
                  text: l10n.joinInvalid,
                  action: l10n.cancel,
                  onTap: _cancel,
                )
              : _offline != null
              ? ErrorView(
                  failure: _offline!,
                  onRetry: () => setState(() {
                    _offline = null;
                    _load();
                  }),
                )
              : FutureBuilder<FamilyPreview>(
                  future: _preview,
                  builder: (context, snap) {
                    // The handler in [_load] rebuilds with what went wrong.
                    if (snap.hasError) return const LoadingView();
                    final p = snap.data;
                    if (p == null) return const LoadingView();
                    return SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            p.name,
                            style: AppTextStyles.title.copyWith(
                              color: scheme.onSurface,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: AppDimens.xs),
                          Text(
                            l10n.joinMemberCount(p.memberCount),
                            style: AppTextStyles.body.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (ref.watch(shareAndSearchEnabledProvider).value ??
                              false) ...[
                            SizedBox(height: AppDimens.lg),
                            Text(
                              l10n.joinWhatYouSee,
                              key: const Key('join_what_you_see'),
                              style: AppTextStyles.body.copyWith(
                                color: scheme.onSurface,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          SizedBox(height: AppDimens.xl),
                          AppButton.primary(
                            onPressed: _busy ? null : _join,
                            busy: _busy,
                            label: l10n.joinConfirmButton,
                          ),
                          SizedBox(height: AppDimens.sm),
                          AppButton.text(
                            expand: true,
                            onPressed: _busy ? null : _cancel,
                            label: l10n.cancel,
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onTap,
  });

  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: AppTextStyles.body.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      SizedBox(height: AppDimens.lg),
      AppButton.secondary(onPressed: onTap, label: action),
    ],
  );
}
