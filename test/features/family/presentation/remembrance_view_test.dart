import 'dart:convert';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/remembrance/anniversary_card.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_view.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/remembrance.dart';

/// A 1x1 PNG.
final _photo = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==',
  ),
);

final List<Story> _stories = [
  for (var i = 1; i <= 4; i++) story('v$i', title: 'Voice $i'),
  story('m1', title: 'About Giddu', narrators: ['mama'], people: ['giddu']),
];

final _played = <List<Story>>[];
var _added = 0;
var _retried = 0;
var _seeAll = 0;

Widget _view({
  Person? person,
  AsyncValue<List<Story>>? stories,
  Anniversary? anniversary,
  ImageProvider? photo,
}) => RemembranceView(
  person: person ?? remembered(),
  stories: stories ?? AsyncData(_stories),
  personNames: const {'mama': 'Mama', 'giddu': 'Giddu'},
  anniversary: anniversary,
  photo: photo,
  onPlayVoice: _played.add,
  onPlayStory: (s) => _played.add([s]),
  onAddMemory: () => _added++,
  onSeeAll: () => _seeAll++,
  onEdit: () {},
  onDetails: () {},
  onRetry: () => _retried++,
);

void main() {
  setUp(() {
    _played.clear();
    _added = 0;
    _retried = 0;
    _seeAll = 0;
  });

  /// Tall, so the whole page is built.
  Future<void> pump(
    WidgetTester tester,
    Widget view, {
    String locale = 'en',
    bool dark = false,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = const Size(375, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppUi.testWrap(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            locale: Locale(locale),
            theme: dark ? AppTheme.dark : AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: view,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('name, years, three voices, See all and memories', (t) async {
    await pump(t, _view());

    expect(find.text('Giddu Mahmoud'), findsOneWidget);
    expect(find.text('1934 – 2021'), findsOneWidget);
    expect(find.text('In his own voice · 4'.toUpperCase()), findsOneWidget);
    expect(find.text('Voice 3'), findsOneWidget);
    expect(find.text('Voice 4'), findsNothing);
    expect(find.text('About Giddu'), findsOneWidget);
    expect(find.byType(AnniversaryCard), findsNothing);
    // English shows nothing extra.
    expect(find.textContaining('mercy'), findsNothing);
    expect(find.textContaining('الله'), findsNothing);
    await t.expectAccessible();

    await t.tap(find.text('Play his voice'));
    await t.tap(find.text('Add a memory'));
    await t.tap(find.text(l10nEn.personSeeAll(4)));
    expect(_played.single.map((s) => s.id), ['v1', 'v2', 'v3', 'v4']);
    expect((_added, _seeAll), (1, 1));
  });

  testWidgets('the anniversary card, today and around it', (t) async {
    await pump(t, _view(anniversary: (years: 5, isToday: true)));

    expect(find.text('Today, 5 years ago'), findsOneWidget);
    expect(
      find.text(
        'The family is listening to Giddu Mahmoud today. Hear his voice, '
        'or add a memory of him.',
      ),
      findsOneWidget,
    );
    await t.expectAccessible();

    await pump(t, _view(anniversary: (years: 1, isToday: false)));
    expect(find.text('This week, 1 year ago'), findsOneWidget);
  });

  final lines = {
    PersonGender.male: 'الله يرحمه',
    PersonGender.female: 'الله يرحمها',
  };
  for (final gender in [...lines.keys, null]) {
    testWidgets('Arabic, ${gender?.name ?? 'unknown gender'}', (t) async {
      await pump(
        t,
        _view(
          person: remembered(gender: gender),
          anniversary: (years: 5, isToday: true),
        ),
        locale: 'ar',
      );

      for (final line in lines.values) {
        expect(
          find.text(line),
          line == lines[gender] ? findsOneWidget : findsNothing,
        );
      }
      expect(find.text('النهارده، من ٥ سنين'), findsOneWidget);
      await t.expectAccessible();
    });
  }

  testWidgets('English never guesses a gender', (t) async {
    await pump(t, _view(person: remembered(gender: null)));

    expect(find.text("Hear Giddu Mahmoud's voice"), findsOneWidget);
    expect(find.textContaining(RegExp(r'\b(his|her|him)\b')), findsNothing);
  });

  testWidgets('the switch off hides the Arabic line', (t) async {
    await pump(t, _view(person: remembered(mercy: false)), locale: 'ar');

    expect(find.textContaining('الله يرحم'), findsNothing);
  });

  testWidgets('with a photo, dark, large text', (t) async {
    await pump(
      t,
      _view(photo: _photo, anniversary: (years: 5, isToday: true)),
      locale: 'ar',
      dark: true,
      textScale: 2,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('remembrance_portrait')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
    await t.expectAccessible();
  });

  testWidgets('no stories: no play button, a quiet line', (t) async {
    await pump(
      t,
      _view(
        stories: const AsyncData([]),
        anniversary: (years: 5, isToday: true),
      ),
    );

    expect(find.byKey(const Key('remembrance_play')), findsNothing);
    expect(
      find.text(
        'The family is remembering Giddu Mahmoud. Add a memory of him.',
      ),
      findsOneWidget,
    );
    expect(find.text('No memories from the family yet.'), findsOneWidget);
    await t.expectAccessible();
  });

  testWidgets('loading, then an error with retry', (t) async {
    await pump(t, _view(stories: const AsyncLoading()));
    expect(find.byKey(const Key('remembrance_add_memory')), findsOneWidget);

    await pump(
      t,
      _view(stories: const AsyncError(NetworkFailure(), StackTrace.empty)),
    );
    await t.tap(find.text(l10nEn.retry));
    expect(_retried, 1);
  });

  testWidgets('hostile text is only text', (t) async {
    final name = '<script>alert(1)</script> {name} ${'ا' * 200}';
    await pump(
      t,
      _view(
        person: remembered(name: name),
        stories: AsyncData([story('x', title: "'; drop table stories; --")]),
        anniversary: (years: 5, isToday: true),
      ),
    );

    expect(t.takeException(), isNull);
    expect(find.text(name), findsOneWidget);
  });
}
