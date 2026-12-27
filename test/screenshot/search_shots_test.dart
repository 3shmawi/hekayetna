@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/router/app_redirect.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/story_search_page.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'real_font_screens_test.dart' show loadRealFonts;

/// The story search screen with real fonts on iOS and Android, 390x844 like
/// the Design System artboards (there is no search artboard: it follows the
/// feed's header, cards and the `WhoCanListen` field). Regenerated on
/// demand and compared by eye; not compared in CI.
Future<void> _loadCupertinoIcons() async {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final pkg = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((p) => p['name'] == 'cupertino_icons');
  final root = Uri.parse(
    '${File('.dart_tool/package_config.json').absolute.uri.resolve(pkg['rootUri'] as String)}/',
  );
  final font = File.fromUri(root.resolve('assets/CupertinoIcons.ttf'));
  final loader = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)));
  await loader.load();
}

Future<void> _pump(
  WidgetTester tester, {
  required TargetPlatform platform,
  required bool dark,
  required String locale,
  required String query,
}) async {
  final ios = platform == TargetPlatform.iOS;
  tester.view
    ..physicalSize = const Size(390, 844) * 2
    ..devicePixelRatio = 2
    ..padding = FakeViewPadding(top: ios ? 88 : 48, bottom: ios ? 68 : 0)
    ..viewPadding = FakeViewPadding(top: ios ? 88 : 48, bottom: ios ? 68 : 0);
  addTearDown(tester.view.reset);
  appRouter.go('/stories');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // The previous Home (`home_v2` off); the new
        // one has its own tests.
        homeV2EnabledProvider.overrideWith((_) async => false),
      ],
      child: AppUi.testWrap(
        ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
              platform: platform,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: appRouter,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  unawaited(appRouter.push('/stories/search'));
  await tester.pumpAndSettle();
  expect(find.byType(StorySearchPage), findsOneWidget);
  if (query.isNotEmpty) {
    await tester.enterText(find.byKey(const Key('search_field')), query);
    await tester.pump(kSearchDebounce + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(() async {
    await loadRealFonts();
    await _loadCupertinoIcons();
    demoModeSignedInOverride = true;
    Auth.user.value = null;
  });
  tearDown(() {
    demoModeSignedInOverride = null;
    Auth.user.value = null;
    appRouter.go('/');
  });

  for (final c in const [
    (TargetPlatform.iOS, false, 'en', 'om ali'),
    (TargetPlatform.android, false, 'en', 'om ali'),
    (TargetPlatform.iOS, true, 'ar', ''),
    (TargetPlatform.android, true, 'ar', ''),
    (TargetPlatform.iOS, false, 'en', ''),
    (TargetPlatform.iOS, false, 'en', 'zebra'),
  ]) {
    final (platform, dark, locale, query) = c;
    final name =
        'search_${platform.name}_${dark ? 'dark' : 'light'}_$locale'
        '${query.isEmpty
            ? '_empty'
            : query == 'zebra'
            ? '_none'
            : ''}';
    testWidgets(name, (tester) async {
      await _pump(
        tester,
        platform: platform,
        dark: dark,
        locale: locale,
        query: query,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/$name.png'),
      );
    });
  }
}
