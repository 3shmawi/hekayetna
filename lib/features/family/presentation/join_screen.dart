import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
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

  /// Cleared first, or `/join` would bring the same bad invite back.
  void _pasteAnother() {
    PendingJoin.clear();
    context.go(AppRoutes.join);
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
    final invalid = _code == null || _failed;
    return AppScaffold(
      brand: true,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(AppDimens.xl),
            child: invalid
                ? _invalid(context)
                : _offline != null
                ? _waiting(
                    context,
                    ErrorView(
                      failure: _offline!,
                      onRetry: () => setState(() {
                        _offline = null;
                        _load();
                      }),
                    ),
                  )
                : FutureBuilder<FamilyPreview>(
                    future: _preview,
                    builder: (context, snap) {
                      // The handler in [_load] rebuilds with what went wrong.
                      final p = snap.data;
                      if (snap.hasError || p == null) {
                        return _waiting(context, const LoadingView());
                      }
                      return _confirm(context, p);
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _confirm(BuildContext context, FamilyPreview p) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FamilyBadge(),
        SizedBox(height: AppDimens.lg),
        _Heading(l10n.joinConfirmTitle),
        SizedBox(height: AppDimens.lg),
        Text(
          p.name,
          style: AppTextStyles.title.copyWith(color: scheme.onSurface),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: AppDimens.xs),
        Text(
          l10n.joinMemberCount(p.memberCount),
          style: AppTextStyles.body.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: AppDimens.lg),
        Text(
          l10n.joinWhatYouSee,
          key: const Key('join_what_you_see'),
          style: AppTextStyles.body.copyWith(color: scheme.onSurface),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: AppDimens.xl),
        AppButton.primary(
          wrap: true,
          onPressed: _busy ? null : _join,
          busy: _busy,
          label: l10n.joinConfirmButton,
        ),
        SizedBox(height: AppDimens.sm),
        _cancelButton(context),
      ],
    );
  }

  Widget _invalid(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FamilyBadge(),
        SizedBox(height: AppDimens.lg),
        _Heading(l10n.joinInvalidTitle),
        SizedBox(height: AppDimens.md),
        Text(
          l10n.joinInvalid,
          textAlign: TextAlign.center,
          style: AppTextStyles.body.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        SizedBox(height: AppDimens.xl),
        if (PendingJoin.enabled) ...[
          AppButton.primary(
            key: const Key('join_paste_another'),
            wrap: true,
            label: l10n.joinPasteAnother,
            onPressed: _pasteAnother,
          ),
          SizedBox(height: AppDimens.sm),
        ],
        _cancelButton(context),
      ],
    );
  }

  /// Loading or offline: still with a way out.
  Widget _waiting(BuildContext context, Widget state) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [state, _cancelButton(context)],
  );

  Widget _cancelButton(BuildContext context) => AppButton.text(
    expand: true,
    wrap: true,
    onPressed: _busy ? null : _cancel,
    label: context.l10n.cancel,
  );
}

/// The round olive family icon over the question.
class _FamilyBadge extends StatelessWidget {
  const _FamilyBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: AppDimens.avatarLarge,
        height: AppDimens.avatarLarge,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.primaryContainer,
        ),
        child: Icon(
          AdaptiveIcons.family(context),
          size: AppDimens.avatarLarge / 2,
          color: scheme.primary,
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTextStyles.headline.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}
