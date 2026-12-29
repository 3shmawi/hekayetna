import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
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
    this.hidden = const {},
    this.onReportMember,
    this.onHideMember,
    this.onShowMember,
    this.onLeave,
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

  /// User ids of the members I hid.
  final Set<String> hidden;
  final ValueChanged<FamilyMember>? onReportMember;
  final ValueChanged<FamilyMember>? onHideMember;
  final ValueChanged<FamilyMember>? onShowMember;
  final VoidCallback? onLeave;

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
        _ when persons.value == null => const LoadingView(
          skeleton: SkeletonKind.row,
        ),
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
          AppGroupCard(
            children: [
              for (var i = 0; i < memberList.length; i++)
                FadeSlideIn(
                  index: i,
                  child: _MemberRow(
                    member: memberList[i],
                    isMe: memberList[i].userId == myUserId,
                    isHidden: hidden.contains(memberList[i].userId),
                    onReport: _for(memberList[i], onReportMember),
                    onHide: hidden.contains(memberList[i].userId)
                        ? null
                        : _for(memberList[i], onHideMember),
                    onShow: hidden.contains(memberList[i].userId)
                        ? _for(memberList[i], onShowMember)
                        : null,
                    onRemove: iAmOwner && !memberList[i].isOwner
                        ? () => onRemoveMember(memberList[i])
                        : null,
                  ),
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
          AppGroupCard(
            children: [
              for (var i = 0; i < people.length; i++)
                FadeSlideIn(
                  index: i,
                  child: _PersonRow(
                    person: people[i],
                    onTap: () => onOpenPerson(people[i]),
                  ),
                ),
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
        if (onLeave != null) ...[
          SizedBox(height: AppDimens.xl),
          AppButton.text(
            key: const Key('leave_family'),
            label: s.leaveFamily,
            icon: AdaptiveIcons.signOut(context),
            destructive: true,
            expand: true,
            wrap: true,
            onPressed: onLeave,
          ),
        ],
      ],
    );
  }

  VoidCallback? _for(FamilyMember m, ValueChanged<FamilyMember>? action) =>
      action == null ? null : () => action(m);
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
    return AppSurface(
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

enum _MemberAction { report, hide, show, remove }

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.isMe,
    required this.isHidden,
    this.onReport,
    this.onHide,
    this.onShow,
    this.onRemove,
  });

  final FamilyMember member;
  final bool isMe;
  final bool isHidden;
  final VoidCallback? onReport;
  final VoidCallback? onHide;
  final VoidCallback? onShow;

  /// Null unless I am the owner and they are not.
  final VoidCallback? onRemove;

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
      if (isHidden) s.memberHidden,
    ].join(' · ');
    final items = [
      if (!isMe) ...[
        if (onReport != null)
          AppMenuItem(
            key: const Key('member_report'),
            value: _MemberAction.report,
            label: s.report,
            icon: AdaptiveIcons.report(context),
          ),
        if (onHide != null)
          AppMenuItem(
            key: const Key('member_hide'),
            value: _MemberAction.hide,
            label: s.hideMember,
            icon: AdaptiveIcons.hide(context),
          ),
        if (onShow != null)
          AppMenuItem(
            key: const Key('member_show'),
            value: _MemberAction.show,
            label: s.showMember,
            icon: AdaptiveIcons.show(context),
          ),
        if (onRemove != null)
          AppMenuItem(
            key: Key('remove_member_${member.id}'),
            value: _MemberAction.remove,
            label: s.removeMember,
            icon: AdaptiveIcons.removePerson(context),
            destructive: true,
          ),
      ],
    ];
    return AppListRow(
      leading: PersonAvatar(name: name),
      title: name,
      subtitle: role.isEmpty ? null : role,
      trailing: items.isEmpty
          ? null
          : AppMenuButton<_MemberAction>(
              key: Key('member_menu_${member.id}'),
              tooltip: '${s.storyMore}: $name',
              items: items,
              onSelected: (action) => switch (action) {
                _MemberAction.report => onReport?.call(),
                _MemberAction.hide => onHide?.call(),
                _MemberAction.show => onShow?.call(),
                _MemberAction.remove => onRemove?.call(),
              },
            ),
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
    return AppPressable(
      onTap: onTap,
      child: AppListRow(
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

class _EmptyPeople extends StatelessWidget {
  const _EmptyPeople({required this.onAddPerson});

  final VoidCallback onAddPerson;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppSurface(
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
