import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/family_graph.dart';
import 'package:family_stories/features/family/presentation/family_screens.dart';
import 'package:family_stories/features/family/presentation/person_sheet.dart';
import 'package:family_stories/features/family/presentation/remembrance/feed_anniversary_cards.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_view.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/photos/data/photo_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/remembrance.dart';

class _Family extends Mock implements FamilyRepository {}

class _Photos extends Mock implements PhotoRepository {}

class _Stories extends Mock implements StoryRepository {}

class _FakePerson extends Fake implements Person {}

class _Player extends AudioPlayerController {
  static final queued = <String>[];
  @override
  PlayerState build() => const PlayerState();
  @override
  Future<void> playQueue(List<Story> stories, {String from = 'other'}) async =>
      queued.addAll(stories.map((s) => s.id));
}

const _space = FamilySpace(id: 'sp', name: 'Family', inviteCode: 'X');

void main() {
  late _Family family;
  late _Stories stories;
  late _Photos photos;
  Person? saved;

  setUpAll(() => registerFallbackValue(_FakePerson()));

  setUp(() {
    _Player.queued.clear();
    saved = null;
    family = _Family();
    stories = _Stories();
    photos = _Photos();
    when(family.getMySpace).thenAnswer((_) async => const Success(_space));
    when(
      () => family.listPersons('sp'),
    ).thenAnswer((_) async => Success([saved ?? giddu]));
    when(
      () => family.listRelationships('sp'),
    ).thenAnswer((_) async => const Success([]));
    when(
      () => family.listMembers('sp'),
    ).thenAnswer((_) async => const Success([]));
    when(() => family.updatePerson(any())).thenAnswer((i) async {
      return Success(saved = i.positionalArguments.first as Person);
    });
    when(
      () => photos.listPhotos('sp', personId: any(named: 'personId')),
    ).thenAnswer((_) async => const Success(<Photo>[]));
    // What the repository returns is all this member may hear.
    when(
      () => stories.listStories('sp', filter: any(named: 'filter')),
    ).thenAnswer((_) async => Success([story('mine')]));
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    bool flag = true,
    DateTime? today,
    Locale locale = const Locale('en'),
  }) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        // A new scope each time: the overrides differ between pumps.
        key: UniqueKey(),
        overrides: [
          familyRepositoryProvider.overrideWithValue(family),
          storyRepositoryProvider.overrideWithValue(stories),
          photoRepositoryProvider.overrideWithValue(photos),
          currentUserIdProvider.overrideWithValue('u1'),
          audioPlayerControllerProvider.overrideWith(_Player.new),
          remembranceEnabledProvider.overrideWith((ref) async => flag),
          homeClockProvider.overrideWithValue(
            () => today ?? DateTime(2026, 12, 24, 23, 59),
          ),
        ],
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            locale: locale,
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('the person route', () {
    testWidgets('someone who passed gets their remembrance page', (t) async {
      await pump(t, const PersonDetailScreen(personId: 'giddu'));

      expect(find.byType(RemembranceView), findsOneWidget);
      expect(find.text('Today, 5 years ago'), findsOneWidget);
      await t.expectAccessible();

      await t.tap(find.text('Play his voice'));
      expect(_Player.queued, ['mine']);
    });

    testWidgets('?view=details keeps the plain page', (t) async {
      await pump(t, const PersonDetailScreen(personId: 'giddu', details: true));

      expect(find.byType(RemembranceView), findsNothing);
      expect(find.text(l10nEn.editPerson), findsOneWidget);
    });

    testWidgets('flag off: the page and editing are as before', (t) async {
      await pump(t, const PersonDetailScreen(personId: 'giddu'), flag: false);

      expect(find.byType(RemembranceView), findsNothing);
      await t.tap(find.text(l10nEn.editPerson));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('person_birthday')), findsNothing);
      expect(find.byKey(const Key('person_mercy_switch')), findsNothing);
      await t.tap(find.text(l10nEn.save));
      await t.pumpAndSettle();
      // What another phone set is passed through untouched.
      expect(saved!.deathDate, giddu.deathDate);
      expect(saved!.birthDate, giddu.birthDate);
    });

    testWidgets('edit: both pickers, the switch, clearing a date', (t) async {
      await pump(t, const PersonDetailScreen(personId: 'giddu'));
      await t.tap(find.byKey(const Key('remembrance_edit')));
      await t.pumpAndSettle();

      expect(find.textContaining('Birthday: Mar 2, 1934'), findsOneWidget);
      expect(
        find.textContaining('Date of passing: Dec 24, 2021'),
        findsOneWidget,
      );
      expect(find.text(l10nEn.personDateHint), findsOneWidget);
      await t.expectAccessible();

      await t.ensureVisible(find.byKey(const Key('person_mercy_switch')));
      await t.tap(find.byKey(const Key('person_mercy_switch')));
      await t.tap(find.byKey(const Key('person_birthday_clear')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(l10nEn.save));
      await t.tap(find.text(l10nEn.save));
      await t.pumpAndSettle();

      expect(saved!.showMercyLine, isFalse);
      expect(saved!.birthDate, isNull);
      expect(saved!.deathDate, giddu.deathDate);
      // Still remembered, and the page came back.
      expect(find.byType(RemembranceView), findsOneWidget);
    });

    testWidgets('a picked day keeps its calendar day', (t) async {
      await pump(t, const PersonDetailScreen(personId: 'giddu'));
      await t.tap(find.byKey(const Key('remembrance_edit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('person_passing')));
      await t.pumpAndSettle();
      await t.tap(find.text('3'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(l10nEn.save));
      await t.tap(find.text(l10nEn.save));
      await t.pumpAndSettle();

      expect(saved!.deathDate, DateTime.utc(2021, 12, 3));
    });

    testWidgets('passing before birth is not saved', (t) async {
      saved = Person(
        id: 'giddu',
        spaceId: 'sp',
        fullName: 'Giddu',
        createdBy: 'u1',
        birthDate: DateTime.utc(2020),
        deathDate: DateTime.utc(2019),
      );
      await pump(t, const PersonDetailScreen(personId: 'giddu'));
      await t.tap(find.byKey(const Key('remembrance_edit')));
      await t.pumpAndSettle();
      expect(find.text(l10nEn.personDatesOrder), findsOneWidget);
      await t.ensureVisible(find.text(l10nEn.save));
      await t.tap(find.text(l10nEn.save));
      await t.pumpAndSettle();

      verifyNever(() => family.updatePerson(any()));
    });
  });

  group('the feed card', () {
    Widget cards() => Scaffold(
      body: Consumer(
        builder: (context, ref, _) =>
            ref.watch(feedAnniversariesProvider('sp')).isEmpty
            ? const Text('none')
            : const SingleChildScrollView(
                child: FeedAnniversaryCards(spaceId: 'sp'),
              ),
      ),
    );

    testWidgets('in the window, for a member who can hear him', (t) async {
      await pump(t, cards(), today: DateTime(2026, 12, 27));

      expect(find.text('This week, 5 years ago'), findsOneWidget);
      await t.tap(find.text('Play his voice'));
      expect(_Player.queued, ['mine']);
      await t.expectAccessible();
    });

    testWidgets('not without access, outside the window or with the flag off', (
      t,
    ) async {
      await pump(t, cards(), today: DateTime(2026, 12, 28));
      expect(find.text('none'), findsOneWidget);

      await pump(t, const SizedBox());
      await pump(t, cards(), flag: false);
      expect(find.text('none'), findsOneWidget);

      await pump(t, const SizedBox());
      when(
        () => stories.listStories('sp', filter: any(named: 'filter')),
      ).thenAnswer(
        (_) async => Success([
          story('s', narrators: ['mama']),
        ]),
      );
      await pump(t, cards());
      expect(find.text('none'), findsOneWidget);
    });
  });

  group('the person sheet', () {
    Future<PersonAction?> open(WidgetTester t, {bool flag = true}) async {
      PersonAction? action;
      await pump(
        t,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => action = await showPersonSheet(
                context,
                graph: FamilyGraph.build(
                  persons: [giddu],
                  relationships: const [],
                ),
                personId: 'giddu',
              ),
              child: const Text('open'),
            ),
          ),
        ),
        flag: flag,
        locale: const Locale('ar'),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      return action;
    }

    testWidgets('someone who passed: line, memory and their page', (t) async {
      await open(t);

      expect(find.text('الله يرحمه'), findsOneWidget);
      expect(find.text(l10nAr.remembranceAddMemory), findsOneWidget);
      expect(find.byKey(const Key('person_see_page')), findsOneWidget);
      expect(find.text(l10nAr.personRecordHim), findsNothing);
      await t.expectAccessible();
    });

    testWidgets('flag off: as before', (t) async {
      await open(t, flag: false);

      expect(find.textContaining('الله يرحم'), findsNothing);
      expect(find.text(l10nAr.personRecordHim), findsOneWidget);
      expect(find.byKey(const Key('person_see_page')), findsNothing);
    });

    testWidgets('long press offers a memory instead of recording him', (
      t,
    ) async {
      await pump(
        t,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showPersonQuickMenu(context, name: 'Giddu', remembered: true),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();

      expect(find.text('Add a memory'), findsOneWidget);
      expect(find.byType(AppListRow), findsNWidgets(3));
    });
  });
}
