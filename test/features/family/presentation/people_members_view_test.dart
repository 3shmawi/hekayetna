import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/people_members_view.dart';
import 'package:family_stories/features/onboarding/data/onboarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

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
  Map<String, int> counts = const {},
  bool report = false,
}) => PeopleMembersView(
  storyCounts: counts,
  onReportMember: report ? (_) {} : null,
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

  testWidgets('data: invite, members, people and no code', (tester) async {
    final c = _Calls();
    await tester.pumpApp(_view(c));
    await tester.pumpAndSettle();
    // The name is on the map and the code on Invite only (spec 21).
    expect(find.textContaining('7K4'), findsNothing);
    expect(find.text(l10nEn.inviteCodeLabel), findsNothing);
    expect(find.text('Mohamed'), findsOneWidget);
    expect(
      find.text('${l10nEn.familyYou} · ${l10nEn.ownerRole}'),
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

  testWidgets('members: the owner, then me, then by name', (tester) async {
    FamilyMember member(String id, String name, [String role = 'member']) =>
        FamilyMember(id: id, userId: id, displayName: name, role: role);
    await tester.pumpApp(
      _view(
        _Calls(),
        me: 'me',
        report: true,
        members: AsyncData([
          member('z', 'zeinab'),
          member('me', 'Youssef'),
          member('a', 'Amal'),
          member('o', 'Ziad', 'owner'),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    final tops = [
      for (final name in ['Ziad', 'Youssef', 'Amal', 'zeinab'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
    // Nobody has a menu on their own row.
    expect(find.byKey(const Key('member_menu_me')), findsNothing);
    expect(find.byKey(const Key('member_menu_o')), findsOneWidget);
  });

  testWidgets('people: most stories first, then by name', (tester) async {
    Person person(String id, String name, {String? born}) => Person(
      id: id,
      spaceId: 'sp',
      fullName: name,
      createdBy: 'u1',
      approxBirthDate: born,
    );
    final people = [
      person('h', 'Hassan', born: '1980'),
      person('n', 'Nour'),
      person('g', 'giddu', born: '1945'),
      person('s', 'Sitto'),
      person('a', 'Amal'),
    ];
    final original = [...people];
    await tester.pumpApp(
      _view(
        _Calls(),
        persons: AsyncData(people),
        counts: const {'s': 23, 'g': 14, 'n': 1, 'a': 1},
      ),
    );
    await tester.pumpAndSettle();
    final names = ['Sitto', 'giddu', 'Amal', 'Nour', 'Hassan'];
    final tops = [
      for (final name in names) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text(l10nEn.personStoryCount(23)), findsOneWidget);
    expect(find.text(l10nEn.personStoryCount(1)), findsNWidgets(2));
    // Stories take the line; the years show only without any.
    expect(find.text('1945'), findsNothing);
    expect(find.text('1980'), findsOneWidget);
    // The provider's list is not reordered.
    expect(people, original);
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

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('$locale: 320 wide at twice the text size', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpApp(
        _view(
          _Calls(),
          counts: const {'p1': 23},
          draft: const OnboardingDraft(name: 'Mohamed', father: 'Ahmed'),
        ),
        locale: locale,
      );
      tester.view.physicalSize = const Size(320, 640) * 3;
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('people_add_person')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('renders in Arabic', (tester) async {
    await tester.pumpApp(_view(_Calls()), locale: const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text(l10nAr.familyManageTitle), findsOneWidget);
    expect(find.text(l10nAr.familyPeople), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.expectAccessible();
  });
}
