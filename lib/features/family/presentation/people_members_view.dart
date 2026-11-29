import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// People & members (Design System): the family card with its invite code,
/// the one-time "add the welcome names" card, the members who have
/// accounts, and every person in the family directory. Pure UI: data and
/// callbacks in, so tests and goldens render every state.
class PeopleMembersView extends StatelessWidget {
  const PeopleMembersView({
    required this.space,
    required this.members,
    required this.persons,
    required this.myUserId,
    required this.onInvite,
    required this.onAddPerson,
    required this.onOpenPerson,
    required this.onRemoveMember,
    required this.onRetry,
    this.seedDraft,
    this.onSeedAdd,
    this.onSeedDismiss,
    super.key,
  });

  /// The family.
  final FamilySpace space;
  final AsyncValue<List<FamilyMember>> members;
  final AsyncValue<List<Person>> persons;
  final String? myUserId;
  final VoidCallback onInvite;
  final VoidCallback onAddPerson;
  final ValueChanged<Person> onOpenPerson;
  final ValueChanged<FamilyMember> onRemoveMember;
  final VoidCallback onRetry;

  /// Names typed on the welcome screens, offered once as people.
  final OnboardingDraft? seedDraft;
  final VoidCallback? onSeedAdd;
  final VoidCallback? onSeedDismiss;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      title: s.familyManageTitle,
      actions: [
        AppIconButton(
          key: const Key('people_add_person'),
          icon: AdaptiveIcons.addPerson(context),
          tooltip: s.addPerson,
          onPressed: onAddPerson,
        ),
      ],
      body: switch (persons) {
        AsyncError(:final error) when persons.value == null => ErrorView(
          failure: AppFailure.from(error),
          onRetry: onRetry,
        ),
        _ when persons.value == null => const LoadingView(),
        _ => _list(context, persons.value!),
      },
    );
  }

  Widget _list(BuildContext context, List<Person> people) {
    final s = context.l10n;
    final memberList = members.value ?? const <FamilyMember>[];
    final iAmOwner = memberList.any((m) => m.userId == myUserId && m.isOwner);
    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.sm,
        AppDimens.lg,
        AppDimens.xxl,
      ),
      children: [
        _FamilyCard(space: space, onInvite: onInvite),
        if (seedDraft case final draft?) ...[
          SizedBox(height: AppDimens.lg),
          _SeedCard(
            draft: draft,
            onAdd: onSeedAdd ?? () {},
            onDismiss: onSeedDismiss ?? () {},
          ),
        ],
        if (memberList.isNotEmpty) ...[
          SizedBox(height: AppDimens.xl),
          _SectionHeader(label: s.members, count: memberList.length),
          SizedBox(height: AppDimens.sm),
          _Group(
            children: [
              for (final m in memberList)
                _MemberRow(
                  member: m,
                  isMe: m.userId == myUserId,
                  canRemove: iAmOwner && !m.isOwner,
                  onRemove: () => onRemoveMember(m),
                ),
            ],
          ),
        ],
        SizedBox(height: AppDimens.xl),
        _SectionHeader(label: s.familyPeople, count: people.length),
        SizedBox(height: AppDimens.sm),
        if (people.isEmpty)
          _EmptyPeople(onAddPerson: onAddPerson)
        else
          _Group(
            children: [
              for (final p in people)
                _PersonRow(person: p, onTap: () => onOpenPerson(p)),
            ],
          ),
        if (people.isNotEmpty) ...[
          SizedBox(height: AppDimens.lg),
          AppButton.secondary(
            label: s.addPerson,
            icon: AdaptiveIcons.addPerson(context),
            onPressed: onAddPerson,
          ),
        ],
      ],
    );
  }
}

/// The family's name, its invite code, and the Invite button.
class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.space, required this.onInvite});

  final FamilySpace space;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final code = InviteCode.parse(space.inviteShortCode);
    return _Surface(
      padding: EdgeInsets.all(AppDimens.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            space.name,
            style: AppTextStyles.headline.copyWith(color: scheme.onSurface),
          ),
          if (code case final ShortInviteCode c) ...[
            SizedBox(height: AppDimens.xs),
            // Isolated left-to-right so Arabic around it can't scramble it.
            Text(
              '${s.inviteCodeLabel}: \u2066${c.display}\u2069',
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          SizedBox(height: AppDimens.lg),
          AppButton.primary(
            key: const Key('people_invite'),
            label: s.inviteTitle,
            icon: AdaptiveIcons.share(context),
            onPressed: onInvite,
          ),
        ],
      ),
    );
  }
}

/// The one-time card offering to add the welcome-screen names as people.
class _SeedCard extends StatelessWidget {
  const _SeedCard({
    required this.draft,
    required this.onAdd,
    required this.onDismiss,
  });

  final OnboardingDraft draft;
  final VoidCallback onAdd;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final separator = s.localeName == 'ar' ? '، ' : ', ';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.onboardingSeedTitle,
              style: AppTextStyles.title.copyWith(color: scheme.onSurface),
            ),
            SizedBox(height: AppDimens.xs),
            Text(
              s.onboardingSeedBody(draft.names.join(separator)),
              style: AppTextStyles.body.copyWith(color: scheme.onSurface),
            ),
            SizedBox(height: AppDimens.md),
            AppButton.primary(
              key: const Key('seed_tree_add'),
              label: s.onboardingSeedAdd,
              onPressed: onAdd,
            ),
            SizedBox(height: AppDimens.sm),
            AppButton.secondary(
              key: const Key('seed_tree_dismiss'),
              label: s.onboardingSeedDismiss,
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

/// "MEMBERS · 3": a section label with its count.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(child: AppSectionLabel(label)),
        Text(
          '$count',
          style: AppTextStyles.countBadge.copyWith(color: scheme.primary),
        ),
      ],
    );
  }
}

/// Rows grouped on one surface card, separated by hairlines.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = context.hk.line;
    return _Surface(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: line),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.isMe,
    required this.canRemove,
    required this.onRemove,
  });

  final FamilyMember member;
  final bool isMe;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final name = member.displayName.trim().isEmpty
        ? s.memberNoName
        : member.displayName;
    final role = [
      if (member.isOwner) s.ownerRole,
      if (isMe) s.familyYou,
    ].join(' · ');
    return _Row(
      leading: PersonAvatar(name: name),
      title: name,
      subtitle: role.isEmpty ? null : role,
      trailing: canRemove
          ? AppIconButton(
              key: Key('remove_member_${member.id}'),
              icon: AdaptiveIcons.removePerson(context),
              tooltip: '${s.removeMember}: $name',
              onPressed: onRemove,
            )
          : null,
      subtitleColor: member.isOwner ? scheme.primary : null,
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.onTap});

  final Person person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final years = [
      person.approxBirthDate,
      person.approxDeathDate,
    ].whereType<String>().where((y) => y.trim().isNotEmpty).join(' – ');
    return InkWell(
      onTap: onTap,
      child: _Row(
        leading: PersonAvatar(name: person.fullName),
        title: person.fullName,
        subtitle: years.isEmpty ? null : years,
        trailing: Icon(
          AdaptiveIcons.forward(context),
          color: scheme.onSurfaceVariant,
          size: AppDimens.iconMd,
        ),
      ),
    );
  }
}

/// One row: avatar, name and a caption line, and an action at the end.
/// At least 64px tall so it is easy to tap.
class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.subtitleColor,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: AppDimens.targetMin + AppDimens.lg,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          AppDimens.sm,
          AppDimens.sm,
          AppDimens.sm,
        ),
        child: Row(
          children: [
            leading,
            SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: subtitleColor ?? scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[SizedBox(width: AppDimens.sm), trailing!],
            if (trailing == null) SizedBox(width: AppDimens.sm),
          ],
        ),
      ),
    );
  }
}

class _EmptyPeople extends StatelessWidget {
  const _EmptyPeople({required this.onAddPerson});

  final VoidCallback onAddPerson;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return _Surface(
      padding: EdgeInsets.all(AppDimens.xl),
      child: EmptyView(
        message: s.treeEmpty,
        icon: AdaptiveIcons.family(context),
        actionLabel: s.addPerson,
        onAction: onAddPerson,
      ),
    );
  }
}

/// A Design System surface card: `surface`, hairline border, `radius-lg`,
/// the light-theme card shadow.
class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppDimens.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: context.hk.line),
        boxShadow: AppTheme.cardShadow(scheme.brightness),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}
