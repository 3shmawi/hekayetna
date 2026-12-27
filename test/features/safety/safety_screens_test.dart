import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/safety/data/demo_safety_repository.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/presentation/report_sheet.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

/// Fails the first report, then works.
class _FlakySafety extends DemoSafetyRepository {
  int calls = 0;

  @override
  Future<Result<void>> reportContent({
    required ReportTarget type,
    required String targetId,
    required ReportReason reason,
    String note = '',
  }) async =>
      ++calls == 1 ? const Failed(NetworkFailure()) : const Success(null);
}

/// A family with only me left in it.
class _OnlyMe extends DemoFamilyRepository {
  @override
  Future<Result<List<FamilyMember>>> listMembers(String spaceId) async =>
      const Success([
        FamilyMember(
          id: 'm1',
          userId: 'demo-user',
          displayName: 'Me',
          role: 'owner',
        ),
      ]);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void phone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  // Sheets live on the root navigator, so the scope is above the app.
  Future<void> pumpScoped(
    WidgetTester tester,
    Widget child, {
    List<Override> overrides = const [],
    Locale locale = const Locale('en'),
  }) async {
    phone(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: AppUi.testWrap(
          ScreenUtilInit(
            designSize: AppDimens.designSize,
            builder: (context, _) => MaterialApp(
              locale: locale,
              theme: AppTheme.light,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('terms', () {
    bool? agreed;

    Widget host() => Scaffold(
      body: Consumer(
        builder: (context, ref, _) => Center(
          child: TextButton(
            onPressed: () async =>
                agreed = await ensureTermsAccepted(context, ref),
            child: const Text('go'),
          ),
        ),
      ),
    );

    setUp(() => agreed = null);

    Future<void> open(WidgetTester tester, {Locale? locale}) async {
      await pumpScoped(
        tester,
        host(),
        overrides: [termsRequiredProvider.overrideWithValue(true)],
        locale: locale ?? const Locale('en'),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('agreeing is remembered: asked once', (tester) async {
      await open(tester);
      expect(find.text(l10nEn.termsSheetTitle), findsOneWidget);
      await tester.expectAccessible();

      await tester.ensureVisible(find.byKey(const Key('terms_agree')));
      await tester.tap(find.byKey(const Key('terms_agree')));
      await tester.pumpAndSettle();
      expect(agreed, isTrue);

      agreed = null;
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(agreed, isTrue);
      expect(find.text(l10nEn.termsSheetTitle), findsNothing);
    });

    testWidgets('"Not now" declines and asks again', (tester) async {
      await open(tester);
      await tester.ensureVisible(find.byKey(const Key('terms_not_now')));
      await tester.tap(find.byKey(const Key('terms_not_now')));
      await tester.pumpAndSettle();
      expect(agreed, isFalse);

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text(l10nEn.termsSheetTitle), findsOneWidget);
    });

    testWidgets('scrolls at large text, in Arabic', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, locale: const Locale('ar'));
      expect(find.text(l10nAr.termsSheetTitle), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('terms_not_now')));
      expect(tester.takeException(), isNull);
      await tester.expectAccessible();
    });
  });

  testWidgets('report: needs a reason, keeps a failure, then thanks', (
    tester,
  ) async {
    final safety = _FlakySafety();
    await pumpScoped(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => showReportSheet(
              context,
              ref,
              target: ReportTarget.story,
              targetId: 's1',
            ),
            child: const Text('go'),
          ),
        ),
      ),
      overrides: [safetyRepositoryProvider.overrideWithValue(safety)],
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    final send = find.byKey(const Key('report_send'));

    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(safety.calls, 0);
    await tester.expectAccessible();

    final reason = find.byKey(const Key('report_reason_privacy'));
    await tester.ensureVisible(reason);
    await tester.tap(reason);
    await tester.pumpAndSettle();
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report_error')), findsOneWidget);
    expect(find.text(l10nEn.reportTitle), findsOneWidget);

    await tester.ensureVisible(send);
    await tester.tap(send);
    // Not settled: the message fades out on its own.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(safety.calls, 2);
    expect(find.text(l10nEn.reportTitle), findsNothing);
    expect(find.text(l10nEn.reportSent), findsOneWidget);
    await tester.pumpAndSettle();
  });

  group('members', () {
    testWidgets('hide asks first, marks the row, and can be undone', (
      tester,
    ) async {
      await pumpScoped(tester, const FamilyHomeScreen());
      expect(find.byKey(const Key('member_menu_m1')), findsNothing);
      final menu = find.byKey(const Key('member_menu_m2'));

      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member_report')), findsOneWidget);
      expect(find.byKey(const Key('remove_member_m2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('member_hide')));
      await tester.pumpAndSettle();
      await tester.expectAccessible();
      await tester.tap(find.byKey(const Key('hide_member_confirm')));
      await tester.pumpAndSettle();
      expect(find.textContaining(l10nEn.memberHidden), findsOneWidget);

      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('member_show')));
      await tester.pumpAndSettle();
      expect(find.textContaining(l10nEn.memberHidden), findsNothing);
    });

    testWidgets('a member who is not the owner cannot remove', (tester) async {
      await pumpScoped(
        tester,
        const FamilyHomeScreen(),
        overrides: [currentUserIdProvider.overrideWithValue('someone-else')],
      );
      await tester.tap(find.byKey(const Key('member_menu_m2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('member_report')), findsOneWidget);
      expect(find.byKey(const Key('remove_member_m2')), findsNothing);
    });

    for (final (name, repo, last) in [
      ('others stay', DemoFamilyRepository(), false),
      ('I am the last', _OnlyMe(), true),
    ]) {
      testWidgets('leaving, when $name', (tester) async {
        await pumpScoped(
          tester,
          const FamilyHomeScreen(),
          overrides: [familyRepositoryProvider.overrideWithValue(repo)],
        );
        final leave = find.byKey(const Key('leave_family'));
        await tester.scrollUntilVisible(leave, 200);
        await tester.ensureVisible(leave);
        await tester.pumpAndSettle();
        await tester.tap(leave);
        await tester.pumpAndSettle();

        expect(
          find.text(l10nEn.leaveFamilyLastBody),
          last ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(l10nEn.leaveFamilyBody),
          last ? findsNothing : findsOneWidget,
        );
        expect(
          find.text(l10nEn.leaveFamilyDeleteAll),
          last ? findsOneWidget : findsNothing,
        );
        await tester.expectAccessible();

        await tester.tap(find.byKey(const Key('leave_family_cancel')));
        await tester.pumpAndSettle();
        expect(await repo.getMySpace().unwrap(), isNotNull);
      });
    }
  });

  group('person page', () {
    Future<void> openPerson(WidgetTester tester, {String? me}) => pumpScoped(
      tester,
      const PersonDetailScreen(personId: 'p-sitto', details: true),
      overrides: [if (me != null) currentUserIdProvider.overrideWithValue(me)],
    );

    Future<void> openPhoto(WidgetTester tester) async {
      final thumb = find.byKey(const Key('photo_thumb_photo-sample-1'));
      await tester.scrollUntilVisible(thumb, 200);
      await tester.ensureVisible(thumb);
      await tester.pumpAndSettle();
      await tester.tap(thumb);
      await tester.pumpAndSettle();
    }

    testWidgets('who added them can remove, not report', (tester) async {
      await openPerson(tester);
      await tester.tap(find.byKey(const Key('person_menu')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('person_report')), findsNothing);
      await tester.tap(find.byKey(const Key('person_remove')));
      await tester.pumpAndSettle();
      expect(find.text(l10nEn.personRemoveBody), findsOneWidget);
      await tester.expectAccessible();
    });

    testWidgets('someone else can only report', (tester) async {
      await openPerson(tester, me: 'someone-else');
      await tester.tap(find.byKey(const Key('person_menu')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('person_report')), findsOneWidget);
      expect(find.byKey(const Key('person_remove')), findsNothing);
    });

    testWidgets('the uploader deletes a photo, after a question', (
      tester,
    ) async {
      await openPerson(tester);
      await openPhoto(tester);
      expect(find.byKey(const Key('photo_report')), findsNothing);
      await tester.expectAccessible();

      await tester.ensureVisible(find.byKey(const Key('photo_delete')));
      await tester.tap(find.byKey(const Key('photo_delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo_delete_confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('photo_thumb_photo-sample-1')), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('someone else can report a photo, not delete it', (
      tester,
    ) async {
      await openPerson(tester, me: 'someone-else');
      await openPhoto(tester);
      expect(find.byKey(const Key('photo_report')), findsOneWidget);
      expect(find.byKey(const Key('photo_delete')), findsNothing);
      await tester.expectAccessible();
    });
  });
}
