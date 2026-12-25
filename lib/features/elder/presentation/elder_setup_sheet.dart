import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/elder/data/elder_mode.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings › Elder mode: asks who the phone is for, then turns it on and
/// opens the elder home.
Future<void> turnOnElderMode(BuildContext context, WidgetRef ref) async {
  final personId = await showAppSheet<String>(
    context,
    builder: (_) => const ElderSetupSheet(),
  );
  if (personId == null || !context.mounted) return;
  ref
      .read(settingsControllerProvider.notifier)
      .setElderMode(personId, setByName: await _myName(ref));
  unawaited(Analytics.capture('elder_mode_enabled'));
  ElderMode.active.value = true;
  if (context.mounted) context.go(AppRoutes.elderHome);
}

/// What the family calls the member setting it up; null when unknown.
Future<String?> _myName(WidgetRef ref) async {
  try {
    final space = await ref.read(currentSpaceProvider.future);
    if (space == null) return null;
    final members = await ref.read(membersProvider(space.id).future);
    final uid = ref.read(currentUserIdProvider);
    final name = members.where((m) => m.userId == uid).firstOrNull?.displayName;
    return name == null || name.isEmpty ? null : name;
  } on Object {
    return null; // only shown in the turn-off dialog
  }
}

/// "Who is this phone for?": the living people of the family, the one linked
/// to this account picked already.
class ElderSetupSheet extends ConsumerStatefulWidget {
  const ElderSetupSheet({super.key});

  @override
  ConsumerState<ElderSetupSheet> createState() => _ElderSetupSheetState();
}

class _ElderSetupSheetState extends ConsumerState<ElderSetupSheet> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final space = ref.watch(currentSpaceProvider);
    final spaceId = space.value?.id;
    final persons = spaceId == null
        ? null
        : ref.watch(personsProvider(spaceId));
    final uid = ref.watch(currentUserIdProvider);
    final living = [
      for (final p in persons?.value ?? const <Person>[])
        if (!isRemembered(p)) p,
    ];
    final selected =
        _picked ?? living.where((p) => p.linkedUserId == uid).firstOrNull?.id;
    final loading =
        space.isLoading || (spaceId != null && (persons?.isLoading ?? false));
    final error = space.error ?? persons?.error;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppDimens.xs,
        children: [
          Semantics(
            header: true,
            child: Text(
              s.elderWho,
              style: AppTextStyles.title.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          if (loading)
            const LoadingView()
          else if (error != null) ...[
            Text(s.errorUnknown, style: AppTextStyles.body),
            AppButton.secondary(
              label: s.retry,
              onPressed: () {
                ref.invalidate(currentSpaceProvider);
                if (spaceId != null) ref.invalidate(personsProvider(spaceId));
              },
            ),
          ] else if (living.isEmpty)
            Text(s.elderNoPeople, style: AppTextStyles.body)
          else ...[
            for (final p in living)
              SettingsChoiceRow(
                key: Key('elder_person_${p.id}'),
                label: p.fullName,
                selected: p.id == selected,
                onTap: () => setState(() => _picked = p.id),
              ),
            SizedBox(height: AppDimens.sm),
            AppButton.primary(
              key: const Key('elder_confirm'),
              label: s.elderTurnOn,
              wrap: true,
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(context, selected),
            ),
          ],
        ],
      ),
    );
  }
}
