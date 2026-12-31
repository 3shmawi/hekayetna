import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/features/family/presentation/invite_screen.dart';
import 'package:family_stories/features/family/presentation/join_entry_screen.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/pump_app.dart';

/// Spec 21: the family pages wired to their repositories.
class _Repo extends DemoFamilyRepository {
  /// Null answers from the demo data.
  Result<FamilySpace?>? space;
  Completer<void>? gate;
  Completer<void>? joinGate;

  @override
  Future<Result<FamilySpace?>> getMySpace() async {
    await gate?.future;
    return space ?? await super.getMySpace();
  }

  @override
  Future<Result<String>> rotateInviteCode(String spaceId) async =>
      const Success('AAAAAAA');

  @override
  Future<Result<FamilyPreview>> previewFamily(String inviteCode) async =>
      const Success(FamilyPreview(name: 'F', memberCount: 4));

  @override
  Future<Result<FamilySpace>> joinSpace(String inviteCode) async {
    await joinGate?.future;
    return const Failed(NetworkFailure());
  }
}

class _NoStories extends DemoStoryRepository {
  @override
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  }) async => const Failed(NetworkFailure());
}

Widget _scoped(
  Widget child, {
  _Repo? repo,
  DemoStoryRepository? stories,
  bool? links,
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    familyRepositoryProvider.overrideWithValue(repo ?? _Repo()),
    storyRepositoryProvider.overrideWithValue(stories ?? DemoStoryRepository()),
    currentUserIdProvider.overrideWithValue('demo-user'),
    if (links != null)
      joinLinksEnabledProvider.overrideWith((ref) async => links),
  ],
  child: child,
);

void main() {
  testWidgets('paste an invite: one gap under the title, not two', (t) async {
    await t.pumpApp(const JoinEntryScreen());
    t.view
      ..padding = const FakeViewPadding(top: 59 * 3)
      ..viewPadding = const FakeViewPadding(top: 59 * 3);
    await t.pumpAndSettle();
    final title = t.getRect(find.text(l10nEn.joinSpaceTitle));
    final body = t.getRect(find.text(l10nEn.invitePasteTitle));
    expect(body.top - title.bottom, lessThan(59));
  });

  tearDown(PendingJoin.reset);

  group('paste your invite (join_links)', () {
    test('is on when nothing says otherwise', () async {
      // Tests build without a flavor, which counts as production.
      expect(await joinLinksFlag(), isTrue);
    });

    for (final links in [null, false]) {
      testWidgets('no family, flag ${links ?? 'unset'}', (t) async {
        await t.pumpApp(
          _scoped(
            const FamilyHomeScreen(),
            repo: _Repo()..space = const Success(null),
            links: links,
          ),
        );
        await t.pumpAndSettle();
        // To the end of the first-run screen, where joining is.
        await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await t.pumpAndSettle();
        expect(find.text(l10nEn.joinSpace), findsOneWidget);
        expect(
          find.byKey(const Key('invite_text'), skipOffstage: false),
          links == false ? findsNothing : findsOneWidget,
        );
      });
    }
  });

  group('People & members', () {
    testWidgets('counts the stories I can hear', (t) async {
      await t.pumpApp(_scoped(const FamilyHomeScreen()));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Sitto Amina (sample)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final stories = switch (await DemoStoryRepository().listStories(
        'demo-space',
      )) {
        Success(:final value) => value,
        Failed() => <Story>[],
      };
      final count = stories
          .where((s) => s.narratorIds.contains('p-sitto'))
          .length;
      expect(count, greaterThan(0));
      expect(find.text(l10nEn.personStoryCount(count)), findsWidgets);
    });

    testWidgets('without stories the people still show', (t) async {
      await t.pumpApp(_scoped(const FamilyHomeScreen(), stories: _NoStories()));
      await t.pumpAndSettle();
      expect(find.byType(ErrorView), findsNothing);
      await t.scrollUntilVisible(
        find.text('Sitto Amina (sample)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('about 1948'), findsOneWidget);
    });
  });

  group('Invite', () {
    testWidgets('loading, then the page; loads once', (t) async {
      final repo = _Repo()..gate = Completer<void>();
      await t.pumpApp(_scoped(const InviteScreen(), repo: repo));
      await t.pump();
      expect(find.byType(LoadingView), findsOneWidget);
      expect(find.text(l10nEn.inviteTitle), findsOneWidget);
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(find.byType(InvitePage), findsOneWidget);
      expect(find.text('7K4-QM9X'), findsOneWidget);
      // A rebuild does not ask again.
      repo.space = const Failed(NetworkFailure());
      t.platformDispatcher.textScaleFactorTestValue = 1.1;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpAndSettle();
      expect(find.byType(InvitePage), findsOneWidget);
    });

    testWidgets('a failed load offers Retry', (t) async {
      final repo = _Repo()..space = const Failed(NetworkFailure());
      await t.pumpApp(_scoped(const InviteScreen(), repo: repo));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.errorNetwork), findsOneWidget);
      await t.expectAccessible();
      repo.space = null;
      await t.tap(find.text(l10nEn.retry));
      await t.pumpAndSettle();
      expect(find.byType(InvitePage), findsOneWidget);
    });

    testWidgets('no code: says so, with Retry', (t) async {
      final repo = _Repo()
        ..space = const Success(
          FamilySpace(id: 's', name: 'F', inviteCode: 'x'),
        );
      await t.pumpApp(_scoped(const InviteScreen(), repo: repo));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.inviteNoCode), findsOneWidget);
      expect(find.text(l10nEn.retry), findsOneWidget);
      await t.expectAccessible();
    });

    testWidgets('no family: a way to it', (t) async {
      final repo = _Repo()..space = const Success(null);
      await t.pumpApp(_scoped(const InviteScreen(), repo: repo));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.inviteNoFamily), findsOneWidget);
      expect(find.text(l10nEn.joinOpenFamily), findsOneWidget);
      await t.expectAccessible();
    });

    testWidgets('the owner changes the code', (t) async {
      await t.pumpApp(_scoped(const InviteScreen()));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip(l10nEn.inviteMore));
      await t.pumpAndSettle();
      await t.tap(find.text(l10nEn.inviteChangeCode));
      await t.pumpAndSettle();
      await t.tap(find.text(l10nEn.inviteChangeConfirm));
      await t.pumpAndSettle(const Duration(seconds: 5));
      expect(find.text('AAA-AAAA'), findsOneWidget);
    });
  });

  group('Join', () {
    testWidgets('joining: the buttons wait', (t) async {
      final repo = _Repo()..joinGate = Completer<void>();
      await t.pumpApp(
        _scoped(const JoinScreen(rawCode: '7K4QM9X'), repo: repo),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(l10nEn.joinConfirmButton));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      // The rules come first where they are asked; then the spinner.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    for (final enabled in [true, false]) {
      testWidgets('an invalid invite, join_links $enabled', (t) async {
        PendingJoin.enabled = enabled;
        final router = GoRouter(
          initialLocation: '${AppRoutes.join}/junk',
          routes: [
            GoRoute(
              path: AppRoutes.join,
              builder: (_, _) => const JoinEntryScreen(),
            ),
            GoRoute(
              path: '${AppRoutes.join}/:code',
              builder: (_, s) => JoinScreen(rawCode: s.pathParameters['code']!),
            ),
          ],
        );
        addTearDown(router.dispose);
        t.view
          ..physicalSize = const Size(1125, 2436)
          ..devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          ProviderScope(
            child: ScreenUtilInit(
              designSize: AppDimens.designSize,
              builder: (_, _) => MaterialApp.router(
                theme: AppTheme.light,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                routerConfig: router,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text(l10nEn.joinInvalid), findsOneWidget);
        expect(find.text(l10nEn.cancel), findsOneWidget);
        await t.expectAccessible();
        final paste = find.byKey(const Key('join_paste_another'));
        if (!enabled) {
          expect(paste, findsNothing);
          return;
        }
        await t.tap(paste);
        await t.pumpAndSettle();
        expect(find.byType(JoinEntryScreen), findsOneWidget);
      });
    }

    for (final locale in const [Locale('en'), Locale('ar')]) {
      for (final (name, screen) in [
        ('confirm', () => const JoinScreen(rawCode: '7K4QM9X')),
        ('invalid', () => const JoinScreen(rawCode: 'junk')),
        ('entry', () => const JoinEntryScreen()),
        ('invite', () => const InviteScreen()),
      ]) {
        testWidgets('$name $locale: 320 wide at twice the text', (t) async {
          PendingJoin.enabled = true;
          t.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await t.pumpApp(_scoped(screen()), locale: locale);
          t.view.physicalSize = const Size(320, 640) * 3;
          await t.pumpAndSettle();
          // To the end, so everything is laid out.
          await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
