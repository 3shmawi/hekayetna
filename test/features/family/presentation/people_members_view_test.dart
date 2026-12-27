import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/people_members_view.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

const _space = FamilySpace(
  id: 'sp',
  name: 'Al-Mohager family',
  inviteCode: 'long-code',
  inviteShortCode: '7K4QM9X',
);

const _owner = FamilyMember(
  id: 'm1',
  userId: 'u1',
  displayName: 'Mohamed',
  role: 'owner',
);
const _other = FamilyMember(
  id: 'm2',
  userId: 'u2',
  displayName: 'Salma',
  role: 'member',
);

const _sitto = Person(
  id: 'p1',
  spaceId: 'sp',
  fullName: 'Sitto Fatma',
  createdBy: 'u1',
  approxBirthDate: '1950',
);

class _Calls {
  int invite = 0;
  int add = 0;
  int retry = 0;
  int seedAdd = 0;
  int seedDismiss = 0;
  Person? opened;
  FamilyMember? removed;
}

Widget _view(
  _Calls c, {
  AsyncValue<List<Person>> persons = const AsyncData([_sitto]),
  AsyncValue<List<FamilyMember>> members = const AsyncData([_owner, _other]),
  String? me = 'u1',
  OnboardingDraft? draft,
}) => PeopleMembersView(
  space: _space,
  members: members,
  persons: persons,
  myUserId: me,
  onInvite: () => c.invite++,
  onAddPerson: () => c.add++,
  onOpenPerson: (p) => c.opened = p,
  onRemoveMember: (m) => c.removed = m,
  onRetry: () => c.retry++,
  seedDraft: draft,
  onSeedAdd: () => c.seedAdd++,
  onSeedDismiss: () => c.seedDismiss++,
);

void main() {
  testWidgets('loading shows the loader', (tester) async {
    await tester.pumpApp(_view(_Calls(), persons: const AsyncLoading()));
    await tester.pump();
    expect(find.byType(LoadingView), findsOneWidget);
  });

  testWidgets('error shows ErrorView and retry calls back', (tester) async {
    final c = _Calls();
    await tester.pumpApp(
      _view(c, persons: const AsyncError(NetworkFailure(), StackTrace.empty)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);
    await tester.tap(find.text(l10nEn.retry));
    expect(c.retry, 1);
    await tester.expectAccessible();
  });

  testWidgets('empty people shows EmptyView with an add action', (
    tester,
  ) async {
    final c = _Calls();
    await tester.pumpApp(_view(c, persons: const AsyncData([])));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyView), findsOneWidget);
    final action = find.descendant(
      of: find.byType(EmptyView),
      matching: find.text(l10nEn.addPerson),
    );
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    expect(c.add, 1);
    await tester.expectAccessible();
  });

  testWidgets('data: family card, members, people', (tester) async {
    final c = _Calls();
    await tester.pumpApp(_view(c));
    await tester.pumpAndSettle();
    expect(find.text('Al-Mohager family'), findsOneWidget);
    expect(find.textContaining('7K4'), findsOneWidget);
    expect(find.text('Mohamed'), findsOneWidget);
    expect(
      find.text('${l10nEn.ownerRole} · ${l10nEn.familyYou}'),
      findsOneWidget,
    );
    expect(find.text('Sitto Fatma'), findsOneWidget);

    await tester.tap(find.text('Sitto Fatma'));
    expect(c.opened?.id, 'p1');
    await tester.tap(find.byKey(const Key('people_invite')));
    expect(c.invite, 1);
    await tester.tap(find.byKey(const Key('people_add_person')));
    expect(c.add, 1);
    await tester.expectAccessible();
  });

  testWidgets('owner can remove others, never themself', (tester) async {
    final c = _Calls();
    await tester.pumpApp(_view(c));
    await tester.pumpAndSettle();
    // Removing is in the member's menu; there is none for myself.
    expect(find.byKey(const Key('member_menu_m1')), findsNothing);
    await tester.tap(find.byKey(const Key('member_menu_m2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('remove_member_m1')), findsNothing);
    await tester.tap(find.byKey(const Key('remove_member_m2')));
    await tester.pumpAndSettle();
    expect(c.removed?.id, 'm2');
  });

  testWidgets('a non-owner sees "You" and no remove buttons', (tester) async {
    await tester.pumpApp(_view(_Calls(), me: 'u2'));
    await tester.pumpAndSettle();
    expect(find.text(l10nEn.familyYou), findsOneWidget);
    expect(find.byKey(const Key('remove_member_m1')), findsNothing);
    expect(find.byKey(const Key('remove_member_m2')), findsNothing);
    await tester.expectAccessible();
  });

  testWidgets('seed card add and dismiss call back', (tester) async {
    final c = _Calls();
    await tester.pumpApp(
      _view(
        c,
        draft: const OnboardingDraft(name: 'Mohamed', father: 'Ahmed'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Mohamed, Ahmed'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('seed_tree_add')));
    await tester.tap(find.byKey(const Key('seed_tree_add')));
    await tester.ensureVisible(find.byKey(const Key('seed_tree_dismiss')));
    await tester.tap(find.byKey(const Key('seed_tree_dismiss')));
    expect(c.seedAdd, 1);
    expect(c.seedDismiss, 1);
    await tester.expectAccessible();
  });

  testWidgets('hostile long names render without overflow', (tester) async {
    final long = '${'ا' * 250}<script>alert(1)</script>${'x' * 250}';
    await tester.pumpApp(
      _view(
        _Calls(),
        persons: AsyncData([
          Person(id: 'p9', spaceId: 'sp', fullName: long, createdBy: 'u1'),
        ]),
        members: AsyncData([
          _owner,
          FamilyMember(
            id: 'm9',
            userId: 'u9',
            displayName: long,
            role: 'member',
          ),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.expectAccessible();
  });

  testWidgets('renders in Arabic', (tester) async {
    await tester.pumpApp(_view(_Calls()), locale: const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text(l10nAr.familyManageTitle), findsOneWidget);
    expect(find.text(l10nAr.familyPeople), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.expectAccessible();
  });
}
