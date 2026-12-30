import 'dart:async';
import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/ids.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/family/presentation/leave_family.dart';
import 'package:family_stories/features/family/presentation/people_members_view.dart';
import 'package:family_stories/features/family/presentation/remembrance/person_dates_fields.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_page.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/presentation/photo_image.dart';
import 'package:family_stories/features/photos/presentation/photo_sheet.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/presentation/member_actions.dart';
import 'package:family_stories/features/safety/presentation/report_sheet.dart';
import 'package:family_stories/features/safety/presentation/safety_providers.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/keep_person_switch.dart';
import 'package:family_stories/features/stories/presentation/no_space_view.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

/// People & members: Invite family, the members with accounts and the
/// people directory. Wires providers and actions into [PeopleMembersView].
class FamilyHomeScreen extends ConsumerWidget {
  const FamilyHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.l10n;
    return ref
        .watch(currentSpaceProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => AppScaffold(
            brand: true,
            title: s.familyManageTitle,
            body: const LoadingView(),
          ),
          error: (e, _) => AppScaffold(
            brand: true,
            title: s.familyManageTitle,
            body: ErrorView(
              failure: AppFailure.from(e),
              onRetry: () => ref.invalidate(currentSpaceProvider),
            ),
          ),
          // No family yet: create one or join with a code.
          data: (space) => space == null
              ? AppScaffold(
                  brand: true,
                  title: s.familyManageTitle,
                  body: NoSpaceView(
                    confirm: () => ensureTermsAccepted(context, ref),
                    pasteInvite:
                        ref.watch(joinLinksEnabledProvider).value ?? false,
                    onCreate: ref
                        .read(currentSpaceProvider.notifier)
                        .createSpace,
                    onJoin: ref.read(currentSpaceProvider.notifier).joinSpace,
                  ),
                )
              : _PeopleMembers(space: space),
        );
  }
}

class _PeopleMembers extends ConsumerWidget {
  const _PeopleMembers({required this.space});

  final FamilySpace space;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void reload() {
      ref
        ..invalidate(personsProvider(space.id))
        ..invalidate(membersProvider(space.id));
    }

    // Counted from the stories already loaded for the feed (the ones I can
    // hear). Still loading or failed: the people show without counts.
    final counts = <String, int>{};
    for (final story
        in ref.watch(storyFeedProvider(const StoryFilter())).value ??
            const <Story>[]) {
      for (final id in story.narratorIds.toSet()) {
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    // The welcome screens can leave a draft of first names. Offer to add
    // exactly those people once; nothing is created before the
    // confirmation, and dismissing drops the draft.
    return ValueListenableBuilder<OnboardingDraft?>(
      valueListenable: Onboarding.draft,
      builder: (context, draft, _) => PeopleMembersView(
        storyCounts: counts,
        members: ref.watch(membersProvider(space.id)),
        persons: ref.watch(personsProvider(space.id)),
        myUserId: ref.watch(currentUserIdProvider),
        onInvite: () => unawaited(context.push(AppRoutes.invite)),
        onAddPerson: () => unawaited(
          _editPerson(
            context,
            ref,
            () => ref.invalidate(personsProvider(space.id)),
            spaceId: space.id,
          ),
        ),
        onOpenPerson: (p) =>
            unawaited(context.push(AppRoutes.personDetail(p.id))),
        onRemoveMember: (m) =>
            unawaited(_removeMember(context, ref, m, space.id)),
        onRetry: reload,
        hidden: ref.watch(hiddenMembersProvider).value ?? const {},
        onReportMember: (m) => unawaited(
          showReportSheet(
            context,
            ref,
            target: ReportTarget.member,
            targetId: m.userId,
          ),
        ),
        onHideMember: (m) => unawaited(hideMember(context, m)),
        onShowMember: (m) => unawaited(showMemberAgain(context, m)),
        onLeave: () => unawaited(leaveFamily(context, space)),
        seedDraft: draft,
        onSeedAdd: draft == null
            ? null
            : () => unawaited(_seedTree(context, ref, draft, space.id)),
        onSeedDismiss: () => unawaited(Onboarding.clearDraft()),
      ),
    );
  }
}

class PersonDetailScreen extends ConsumerStatefulWidget {
  const PersonDetailScreen({
    required this.personId,
    this.details = false,
    super.key,
  });
  final String personId;

  /// Relationships, photos and editing even for someone who passed; without
  /// it they get their remembrance page (spec 09).
  final bool details;

  @override
  ConsumerState<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends ConsumerState<PersonDetailScreen> {
  int _reload = 0;
  Future<_PersonBundle>? _bundle;

  void _reloadBundle() => setState(() {
    _reload++;
    _bundle = null;
  });

  Future<_PersonBundle> _load() async {
    final repo = ref.read(familyRepositoryProvider);
    final space = await repo.getMySpace().unwrap();
    if (space == null) return const _PersonBundle(null, [], [], [], []);
    final persons = await repo.listPersons(space.id).unwrap();
    final rels = await repo.listRelationships(space.id).unwrap();
    final members = await repo.listMembers(space.id).unwrap();
    final photos = await ref
        .read(photoRepositoryProvider)
        .listPhotos(space.id, personId: widget.personId)
        .unwrap();
    return _PersonBundle(space, persons, rels, members, photos);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final remembrance = ref.watch(remembranceEnabledProvider);
    return FutureBuilder<_PersonBundle>(
      key: ValueKey(_reload),
      // Kept between rebuilds: a rebuild must not read the family again.
      future: _bundle ??= _load(),
      builder: (context, snap) {
        final bundle = snap.data;
        if (bundle == null) {
          return AppScaffold(
            body: snap.hasError
                ? ErrorView(
                    failure: AppFailure.from(snap.error!),
                    onRetry: _reloadBundle,
                  )
                : const LoadingView(),
          );
        }
        final person = bundle.persons
            .where((p) => p.id == widget.personId)
            .firstOrNull;
        if (person == null) {
          return AppScaffold(body: Center(child: Text(s.errorUnknown)));
        }
        final menu = _personMenu(context, person, bundle.members);
        if (!widget.details && isRemembered(person)) {
          if (remembrance.isLoading) {
            return const AppScaffold(body: LoadingView());
          }
          if (remembrance.value ?? false) {
            return RemembrancePage(
              person: person,
              personNames: {for (final p in bundle.persons) p.id: p.fullName},
              menu: menu,
              onEdit: () => unawaited(
                _editPerson(
                  context,
                  ref,
                  _reloadBundle,
                  spaceId: person.spaceId,
                  person: person,
                ),
              ),
            );
          }
        }
        final rels = bundle.relationships
            .where(
              (r) => r.personId == person.id || r.relatedPersonId == person.id,
            )
            .toList();
        final years = [
          person.approxBirthDate,
          person.approxDeathDate,
        ].whereType<String>().join(' — ');
        return AppScaffold(
          actions: [?menu],
          body: ListView(
            padding: EdgeInsets.all(AppDimens.xl),
            children: [
              Center(
                child: PersonAvatar(
                  name: person.fullName,
                  size: AppDimens.avatarLarge,
                ),
              ),
              SizedBox(height: AppDimens.lg),
              Text(
                person.fullName,
                textAlign: TextAlign.center,
                style: AppTextStyles.headline.copyWith(color: scheme.onSurface),
              ),
              if (years.isNotEmpty)
                Text(
                  years,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (person.bio != null) ...[
                SizedBox(height: AppDimens.lg),
                AppSurface(
                  padding: EdgeInsets.all(AppDimens.lg),
                  child: Text(
                    person.bio!,
                    style: AppTextStyles.body.copyWith(color: scheme.onSurface),
                  ),
                ),
              ],
              KeepPersonSwitch(personId: person.id),
              SizedBox(height: AppDimens.lg),
              AppButton.secondary(
                onPressed: () => _editPerson(
                  context,
                  ref,
                  _reloadBundle,
                  spaceId: person.spaceId,
                  person: person,
                ),
                icon: AdaptiveIcons.edit(context),
                label: s.editPerson,
              ),
              SizedBox(height: AppDimens.xl),
              AppSectionLabel(s.relationships),
              SizedBox(height: AppDimens.sm),
              AppButton.secondary(
                onPressed: bundle.persons.length < 2
                    ? null
                    : () => _addRelationship(context, person, bundle.persons),
                icon: AdaptiveIcons.link(context),
                label: s.addRelationship,
              ),
              SizedBox(height: AppDimens.sm),
              if (rels.isNotEmpty)
                AppGroupCard(
                  children: [
                    for (var i = 0; i < rels.length; i++)
                      FadeSlideIn(
                        index: i,
                        child: _relationshipRow(
                          context,
                          s,
                          person,
                          bundle.persons,
                          rels[i],
                        ),
                      ),
                  ],
                ),
              if (rels.isEmpty)
                Padding(
                  padding: EdgeInsets.all(AppDimens.lg),
                  child: Text(
                    s.addRelationship,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              SizedBox(height: AppDimens.xl),
              AppSectionLabel(s.photos),
              SizedBox(height: AppDimens.sm),
              AppButton.secondary(
                onPressed: () => _addPhoto(context, person),
                icon: AdaptiveIcons.addPhoto(context),
                label: s.addPhoto,
              ),
              SizedBox(height: AppDimens.sm),
              if (bundle.photos.isEmpty)
                Padding(
                  padding: EdgeInsets.all(AppDimens.lg),
                  child: Text(
                    s.addPhoto,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppDimens.sm,
                  crossAxisSpacing: AppDimens.sm,
                  children: [
                    for (var i = 0; i < bundle.photos.length; i++)
                      FadeSlideIn(
                        index: i,
                        child: _photoThumb(context, bundle.photos[i]),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _photoThumb(BuildContext context, Photo photo) => Semantics(
    button: true,
    label: photo.caption ?? context.l10n.photoOpen,
    excludeSemantics: true,
    onTap: () => unawaited(_openPhoto(context, photo)),
    child: AppPressable(
      key: Key('photo_thumb_${photo.id}'),
      onTap: () => unawaited(_openPhoto(context, photo)),
      child: SizedBox.expand(child: PhotoImage(photo: photo)),
    ),
  );

  Future<void> _openPhoto(BuildContext context, Photo photo) async {
    if (await showPhotoSheet(context, photo: photo) && mounted) {
      _reloadBundle();
    }
  }

  /// Remove (who added them, or the family owner) and report (someone
  /// else's entry); null when neither applies.
  Widget? _personMenu(
    BuildContext context,
    Person person,
    List<FamilyMember> members,
  ) {
    final s = context.l10n;
    final me = ref.read(currentUserIdProvider);
    if (me == null) return null;
    final mine = person.createdBy == me;
    final owner = members.any((m) => m.userId == me && m.isOwner);
    return AppMenuButton<bool>(
      key: const Key('person_menu'),
      tooltip: s.storyMore,
      items: [
        if (!mine)
          AppMenuItem(
            key: const Key('person_report'),
            value: false,
            label: s.report,
            icon: AdaptiveIcons.report(context),
          ),
        if (mine || owner)
          AppMenuItem(
            key: const Key('person_remove'),
            value: true,
            label: s.personRemove,
            icon: AdaptiveIcons.delete(context),
            destructive: true,
          ),
      ],
      onSelected: (remove) => unawaited(
        remove
            ? _removePerson(context, person)
            : showReportSheet(
                context,
                ref,
                target: ReportTarget.person,
                targetId: person.id,
              ),
      ),
    );
  }

  Future<void> _removePerson(BuildContext context, Person person) async {
    final s = context.l10n;
    final container = ProviderScope.containerOf(context);
    final show = appMessenger(context);
    final router = GoRouter.maybeOf(context);
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(s.personRemoveTitle(person.fullName)),
        content: Text(s.personRemoveBody),
        actions: [
          AdaptiveDialogAction(
            key: const Key('person_remove_cancel'),
            isDefault: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel),
          ),
          AdaptiveDialogAction(
            key: const Key('person_remove_confirm'),
            isDestructive: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.personRemove),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await container
        .read(familyRepositoryProvider)
        .deletePerson(person.id);
    switch (result) {
      case Failed(:final failure):
        show(failure.message(s));
      case Success():
        unawaited(Analytics.capture('person_removed'));
        container
          ..invalidate(personsProvider(person.spaceId))
          ..invalidate(relationshipsProvider(person.spaceId))
          ..invalidate(membersProvider(person.spaceId));
        show(s.personRemoved);
        if (!context.mounted) return;
        // The page below the details one is this person's too.
        if (router == null) {
          Navigator.of(context).maybePop();
        } else if (!widget.details && router.canPop()) {
          router.pop();
        } else {
          router.go(AppRoutes.family);
        }
    }
  }

  Widget _relationshipRow(
    BuildContext context,
    AppLocalizations s,
    Person person,
    List<Person> persons,
    Relationship r,
  ) {
    final otherId = r.personId == person.id ? r.relatedPersonId : r.personId;
    final other = persons.where((p) => p.id == otherId).firstOrNull;
    final scheme = Theme.of(context).colorScheme;
    return AppListRow(
      leading: Icon(switch (r.type) {
        RelationshipType.parent => AdaptiveIcons.relParent(context),
        RelationshipType.child => AdaptiveIcons.relChild(context),
        RelationshipType.spouse => AdaptiveIcons.relSpouse(context),
        RelationshipType.sibling => AdaptiveIcons.relSibling(context),
      }, color: scheme.onSurfaceVariant),
      title: '${_relLabel(s, r.type)} · ${other?.fullName ?? ''}',
      subtitle: r.status == RelationshipStatus.pending ? s.pending : null,
      trailing: r.status == RelationshipStatus.pending
          ? AppButton.text(
              label: s.confirmed,
              onPressed: () async {
                try {
                  await ref
                      .read(familyRepositoryProvider)
                      .confirmRelationship(r.id)
                      .unwrap();
                  _reloadBundle();
                } on Exception catch (_) {
                  if (context.mounted) showAppMessage(context, s.errorUnknown);
                }
              },
            )
          : null,
    );
  }

  String _relLabel(AppLocalizations s, RelationshipType t) => switch (t) {
    RelationshipType.parent => s.relParent,
    RelationshipType.child => s.relChild,
    RelationshipType.spouse => s.relSpouse,
    RelationshipType.sibling => s.relSibling,
  };

  Future<void> _addRelationship(
    BuildContext context,
    Person person,
    List<Person> persons,
  ) async {
    final s = context.l10n;
    final others = persons.where((p) => p.id != person.id).toList();
    var selected = others.firstOrNull;
    var type = RelationshipType.parent;
    final ok = await showAppSheet<bool>(
      context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppDimens.lg,
            0,
            AppDimens.lg,
            AppDimens.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.addRelationship,
                style: AppTextStyles.title.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(height: AppDimens.lg),
              AppSelectField<Person>(
                label: s.relatedPerson,
                value: selected,
                options: [
                  for (final p in others)
                    AppOption(
                      value: p,
                      label: p.fullName,
                      leading: PersonAvatar(
                        name: p.fullName,
                        size: AppDimens.iconMd,
                      ),
                    ),
                ],
                onChanged: (v) => setSheetState(() => selected = v),
              ),
              SizedBox(height: AppDimens.lg),
              AppSelectField<RelationshipType>(
                label: s.relationships,
                value: type,
                options: [
                  for (final t in RelationshipType.values)
                    AppOption(value: t, label: _relLabel(s, t)),
                ],
                onChanged: (v) => setSheetState(() => type = v),
              ),
              SizedBox(height: AppDimens.lg),
              AppButton.primary(
                label: s.save,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || selected == null) return;
    try {
      await ref
          .read(familyRepositoryProvider)
          .addRelationship(
            personId: person.id,
            relatedPersonId: selected!.id,
            type: type,
          )
          .unwrap();
      _reloadBundle();
    } on Exception catch (_) {
      if (context.mounted) showAppMessage(context, s.errorUnknown);
    }
  }

  /// Pick, describe, and upload a photo of this person. Visibility is the
  /// photo's own setting; tagging or later linking to a story never widens it.
  Future<void> _addPhoto(BuildContext context, Person person) async {
    if (!await ensureTermsAccepted(context, ref) || !context.mounted) return;
    final s = context.l10n;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
    );
    if (picked == null || !context.mounted) return;

    final caption = TextEditingController();
    var visibility = PhotoVisibility.private; // always starts private
    final ok = await showAppSheet<bool>(
      context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppDimens.lg,
            0,
            AppDimens.lg,
            AppDimens.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.addPhoto,
                style: AppTextStyles.title.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(height: AppDimens.lg),
              AppTextField(label: s.photoCaption, controller: caption),
              SizedBox(height: AppDimens.lg),
              AppChoiceList<PhotoVisibility>(
                label: s.whoCanSee,
                value: visibility,
                onChanged: (x) => setSheetState(() => visibility = x),
                options: [
                  for (final v in PhotoVisibility.values)
                    AppOption(
                      value: v,
                      label: v == PhotoVisibility.private
                          ? s.visPrivate
                          : s.visFamily,
                      subtitle: v == PhotoVisibility.private
                          ? s.visPhotoPrivateDesc
                          : s.visPhotoFamilyDesc,
                    ),
                ],
              ),
              SizedBox(height: AppDimens.lg),
              AppButton.primary(
                label: s.save,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;

    try {
      final uid = ref.read(currentUserIdProvider);
      if (uid == null) throw StateError('no session');
      final photoId = newUuid();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : 'jpg';
      // Uploader-namespaced path: the storage insert policy rejects any write
      // outside your own prefix.
      final storagePath = '${person.spaceId}/$uid/$photoId/photo.$ext';
      final repo = ref.read(photoRepositoryProvider);
      await repo.uploadImage(picked.path, storagePath).unwrap();
      try {
        await repo
            .createPhoto(
              Photo(
                id: photoId,
                spaceId: person.spaceId,
                imagePath: storagePath,
                caption: caption.text.trim().isEmpty
                    ? null
                    : caption.text.trim(),
                visibility: visibility,
                uploadedBy: uid,
                personIds: [person.id],
              ),
            )
            .unwrap();
      } on Exception catch (_) {
        // Photo-row insert failed after the upload: remove the orphan object.
        await repo.deleteImage(storagePath).unwrap();
        rethrow;
      }
      _reloadBundle();
    } on Exception catch (_) {
      if (context.mounted) showAppMessage(context, s.errorUnknown);
    }
  }
}

/// Shared create/edit person flow. [person] null means create. On failure the
/// snackbar says so; no fake success.
Future<void> _editPerson(
  BuildContext context,
  WidgetRef ref,
  VoidCallback onSaved, {
  required String spaceId,
  Person? person,
}) async {
  if (!await ensureTermsAccepted(context, ref) || !context.mounted) return;
  final s = context.l10n;
  final name = TextEditingController(text: person?.fullName ?? '');
  final birth = TextEditingController(text: person?.approxBirthDate ?? '');
  final death = TextEditingController(text: person?.approxDeathDate ?? '');
  final bio = TextEditingController(text: person?.bio ?? '');
  var gender = person?.gender;
  // Flag off: no new fields, and what the person has is passed through.
  final remembrance = await ref.read(remembranceEnabledProvider.future);
  if (!context.mounted) return;
  final dates = PersonDates(
    birth: person?.birthDate,
    death: person?.deathDate,
    showMercyLine: person?.showMercyLine ?? true,
  );
  final today = ref.read(homeClockProvider)();
  final ok = await showAppSheet<bool>(
    context,
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            person == null ? s.addPerson : s.editPerson,
            style: AppTextStyles.title.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(height: AppDimens.lg),
          AppTextField(label: s.personName, controller: name),
          SizedBox(height: AppDimens.md),
          AppTextField(label: s.birthDate, controller: birth),
          SizedBox(height: AppDimens.md),
          AppTextField(label: s.deathDate, controller: death),
          SizedBox(height: AppDimens.md),
          if (remembrance) ...[
            PersonDatesFields(dates: dates, approxDeath: death, today: today),
            SizedBox(height: AppDimens.md),
          ],
          AppTextField(label: s.bio, controller: bio, maxLines: 3),
          SizedBox(height: AppDimens.md),
          StatefulBuilder(
            builder: (context, setGender) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSectionLabel(s.personGender),
                SizedBox(height: AppDimens.sm),
                Wrap(
                  spacing: AppDimens.sm,
                  children: [
                    for (final g in PersonGender.values)
                      AppChip(
                        label: g == PersonGender.female
                            ? s.genderFemale
                            : s.genderMale,
                        selected: gender == g,
                        onTap: () =>
                            setGender(() => gender = gender == g ? null : g),
                      ),
                  ],
                ),
                SizedBox(height: AppDimens.xs),
                Text(
                  s.personGenderHint,
                  style: AppTextStyles.caption.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppDimens.lg),
          AppButton.primary(
            label: s.save,
            onPressed: () {
              // Shown under the dates; the sheet stays for a correction.
              if (dates.outOfOrder) {
                showAppMessage(context, s.personDatesOrder);
              } else {
                Navigator.pop(context, true);
              }
            },
          ),
        ],
      ),
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  try {
    final repo = ref.read(familyRepositoryProvider);
    if (person == null) {
      await repo
          .createPerson(
            Person(
              id: '',
              spaceId: spaceId,
              fullName: name.text.trim(),
              approxBirthDate: birth.text.trim().isEmpty
                  ? null
                  : birth.text.trim(),
              approxDeathDate: death.text.trim().isEmpty
                  ? null
                  : death.text.trim(),
              bio: bio.text.trim().isEmpty ? null : bio.text.trim(),
              gender: gender,
              birthDate: dates.birth,
              deathDate: dates.death,
              showMercyLine: dates.showMercyLine,
              createdBy: '',
            ),
          )
          .unwrap();
    } else {
      await repo
          .updatePerson(
            Person(
              id: person.id,
              spaceId: person.spaceId,
              fullName: name.text.trim(),
              photoPath: person.photoPath,
              approxBirthDate: birth.text.trim().isEmpty
                  ? null
                  : birth.text.trim(),
              approxDeathDate: death.text.trim().isEmpty
                  ? null
                  : death.text.trim(),
              bio: bio.text.trim().isEmpty ? null : bio.text.trim(),
              linkedUserId: person.linkedUserId,
              gender: gender,
              birthDate: dates.birth,
              deathDate: dates.death,
              showMercyLine: dates.showMercyLine,
              createdBy: person.createdBy,
            ),
          )
          .unwrap();
    }
    ref.invalidate(personsProvider(spaceId));
    onSaved();
  } on Exception catch (_) {
    if (context.mounted) showAppMessage(context, s.errorUnknown);
  }
}

/// Adds the welcome-screen draft as real people: you first, then each
/// parent with a parent relationship to you. Runs once; the draft is
/// cleared when it succeeds.
Future<void> _seedTree(
  BuildContext context,
  WidgetRef ref,
  OnboardingDraft draft,
  String spaceId,
) async {
  if (!await ensureTermsAccepted(context, ref) || !context.mounted) return;
  final s = context.l10n;
  final message = appMessenger(context);
  try {
    final repo = ref.read(familyRepositoryProvider);
    Person? you;
    if (draft.name.trim().isNotEmpty) {
      you = await repo
          .createPerson(
            Person(
              id: '',
              spaceId: spaceId,
              fullName: draft.name.trim(),
              createdBy: '',
            ),
          )
          .unwrap();
    }
    for (final parentName in [draft.father, draft.mother]) {
      if (parentName.trim().isEmpty) continue;
      final parent = await repo
          .createPerson(
            Person(
              id: '',
              spaceId: spaceId,
              fullName: parentName.trim(),
              createdBy: '',
            ),
          )
          .unwrap();
      if (you != null) {
        await repo
            .addRelationship(
              personId: you.id,
              relatedPersonId: parent.id,
              type: RelationshipType.parent,
            )
            .unwrap();
      }
    }
    await Onboarding.clearDraft();
    ref.invalidate(personsProvider(spaceId));
  } on Exception catch (_) {
    message(s.errorUnknown);
  }
}

Future<void> _removeMember(
  BuildContext context,
  WidgetRef ref,
  FamilyMember member,
  String spaceId,
) async {
  final s = context.l10n;
  final message = appMessenger(context);
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(s.removeMember),
      content: Text(s.removeMemberBody),
      actions: [
        AdaptiveDialogAction(
          key: const Key('remove_member_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          isDefault: true,
          child: Text(s.cancel),
        ),
        AdaptiveDialogAction(
          key: const Key('remove_member_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          isDestructive: true,
          child: Text(s.removeMember),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ref.read(familyRepositoryProvider).removeMember(member.id).unwrap();
    ref.invalidate(membersProvider(spaceId));
  } on Exception catch (_) {
    message(s.errorUnknown);
  }
}

class _PersonBundle {
  const _PersonBundle(
    this.space,
    this.persons,
    this.relationships,
    this.members,
    this.photos,
  );
  final FamilySpace? space;
  final List<Person> persons;
  final List<Relationship> relationships;
  final List<FamilyMember> members;
  final List<Photo> photos;
}
