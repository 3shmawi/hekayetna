@Tags(['golden'])
library;

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/auth/presentation/email_code_view.dart';
import 'package:family_stories/features/auth/presentation/sign_in_invite.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/features/family/presentation/join_entry_screen.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

/// Spec 16, sections 1 and 2, and spec 21: signing in with a code, the invite
/// page, pasting an invite and joining, in light and dark, English and Arabic.
///
///   flutter test --update-goldens test/golden/join_share_golden_test.dart
Widget _codes({String? sentTo, bool invite = false}) => EmailCodeView(
  sentTo: sentTo,
  onLocaleChanged: (_) {},
  invite: invite ? const SignInInvite(open: true) : null,
  inviteFirst: invite,
  onSend: (_) {},
  onVerify: (_) {},
  onChangeEmail: () {},
  onUsePassword: (_) {},
);

Widget _invite(String locale) => InvitePage(
  familyName: locale == 'ar' ? 'عيلة منصور' : 'Mansour family',
  shortCode: const ShortInviteCode('7K4QM9X'),
  isOwner: true,
  onRotate: () async => null,
);

class _Preview extends DemoFamilyRepository {
  _Preview(this.name);
  final String name;
  @override
  Future<Result<FamilyPreview>> previewFamily(String inviteCode) async =>
      Success(FamilyPreview(name: name, memberCount: 4));
}

Widget _join(String locale, String code) => ProviderScope(
  overrides: [
    familyRepositoryProvider.overrideWithValue(
      _Preview(locale == 'ar' ? 'عيلة منصور' : 'Mansour family'),
    ),
  ],
  child: JoinScreen(rawCode: code),
);

Future<void> _shot(
  WidgetTester tester,
  Widget home, {
  required String name,
  required bool dark,
  required String locale,
  String? tap,
}) async {
  tester.view
    ..physicalSize = const Size(375, 812) * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppUi.testWrap(
      ProviderScope(
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(locale),
            theme: dark ? AppTheme.dark : AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: home,
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
  if (tap != null) {
    await tester.tap(find.byKey(Key(tap)));
    await tester.pumpAndSettle();
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUp(() async {
    await loadAppFonts();
    // As in the app: "Paste another invite" is offered.
    PendingJoin.enabled = true;
  });
  tearDown(PendingJoin.reset);

  for (final dark in [false, true]) {
    for (final locale in ['en', 'ar']) {
      final variant = '${dark ? 'dark' : 'light'}_$locale';
      for (final (name, screen) in [
        ('email_code_address', _codes),
        ('email_code_code', () => _codes(sentTo: 'nour@example.com')),
        ('email_code_invite', () => _codes(invite: true)),
        ('invite_code_only', () => _invite(locale)),
        ('invite_qr', () => _invite(locale)),
        ('join_entry', () => const JoinEntryScreen()),
        ('join_confirm', () => _join(locale, '7K4QM9X')),
        ('join_invalid', () => _join(locale, 'junk')),
      ]) {
        testWidgets('${name}_$variant', (tester) async {
          await _shot(
            tester,
            screen(),
            name: '${name}_$variant',
            dark: dark,
            locale: locale,
            tap: name == 'invite_qr' ? 'invite_show_qr' : null,
          );
        });
      }
    }
  }
}
