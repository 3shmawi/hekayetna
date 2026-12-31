import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/presentation/invite_entry.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// `/join` (flag `join_links`): paste or type an invite, then confirm it on
/// the join screen.
class JoinEntryScreen extends StatelessWidget {
  const JoinEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return AppScaffold(
      brand: true,
      title: l10n.joinSpaceTitle,
      body: SafeArea(
        // The header has already taken the top inset.
        top: false,
        child: ListView(
          padding: EdgeInsets.all(AppDimens.xl),
          children: [
            Text(
              l10n.invitePasteTitle,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
            SizedBox(height: AppDimens.lg),
            InviteEntry(
              buttonLabel: l10n.inviteContinue,
              onCode: (code, via) =>
                  context.go('${AppRoutes.joinWith(code.value)}?via=$via'),
            ),
            SizedBox(height: AppDimens.sm),
            AppButton.text(
              expand: true,
              label: l10n.cancel,
              onPressed: () => context.go(AppRoutes.home),
            ),
          ],
        ),
      ),
    );
  }
}
