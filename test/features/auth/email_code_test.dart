import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/features/auth/data/email_code.dart';
import 'package:family_stories/features/auth/data/email_code_flag.dart';
import 'package:family_stories/features/auth/presentation/email_code_view.dart';
import 'package:family_stories/features/auth/presentation/sign_in_page.dart';
import 'package:family_stories/features/auth/presentation/sign_in_view.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_auth_service.dart';
import '../../helpers/pump_app.dart';

void main() {
  late FakeAuthService auth;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    auth = FakeAuthService();
    Auth.service = auth;
    Auth.user.value = null;
    PendingJoin.load(prefs, enabled: true);
  });
  tearDown(() {
    Auth.service = const UnconfiguredAuthService();
    Auth.user.value = null;
    PendingJoin.reset();
  });

  Future<void> pump(
    WidgetTester tester, {
    bool codes = true,
    bool links = false,
    bool inviteOpen = false,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpApp(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
          emailCodeEnabledProvider.overrideWith((_) async => codes),
          joinLinksEnabledProvider.overrideWith((_) async => links),
        ],
        child: SignInPage(inviteOpen: inviteOpen),
      ),
      locale: locale,
    );
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(Key(value));

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.pumpAndSettle();
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await tester.enterText(key('email_code_email'), ' ada@example.com ');
    await tap(tester, 'email_code_send');
  }

  test('reads a code out of anything typed or pasted', () {
    for (final (raw, want) in [
      ('123456', '123456'),
      ('123 456', '123456'),
      ('١٢٣٤٥٦', '123456'),
      ('۱۲۳۴۵۶', '123456'),
      ('Your code is 123456. It works for 60 minutes', '123456'),
      ('الكود \u200f١٢٣ ٤٥٦', '123456'),
      ('123456789', '123456'),
      ('12a3', '123'),
      ('<script>', ''),
      ('', ''),
    ]) {
      expect(extractEmailCode(raw), want, reason: raw);
    }
    expect(extractEmailCode('9' * 100000), '999999');
  });

  testWidgets('flag off keeps the password screen', (tester) async {
    await pump(tester, codes: false);
    expect(find.byType(SignInView), findsOneWidget);
    expect(find.byType(EmailCodeView), findsNothing);
    expect(key('sign_in_use_code'), findsNothing);
    expect(key('sign_in_invite'), findsNothing);
  });

  testWidgets('sends a code, then signs in on the sixth digit, once', (
    tester,
  ) async {
    await pump(tester);
    await send(tester);
    expect(auth.calls, ['sendEmailCode:ada@example.com']);
    expect(find.textContaining('ada@example.com'), findsOneWidget);

    final field = tester.widget<TextField>(key('email_code_field'));
    expect(field.keyboardType, TextInputType.number);
    expect(field.autofillHints, [AutofillHints.oneTimeCode]);

    await tester.enterText(key('email_code_field'), '١٢٣ ٤٥٦');
    await tester.pumpAndSettle();
    expect(auth.calls.last, 'verifyEmailCode');
    expect(auth.calls.where((c) => c == 'verifyEmailCode'), hasLength(1));
    expect(Auth.user.value?.email, 'ada@example.com');
  });

  testWidgets('a wrong code says so; resend waits 60 s', (tester) async {
    await pump(tester);
    await send(tester);
    await tester.enterText(key('email_code_field'), '000000');
    await tester.pumpAndSettle();
    expect(find.text(l10nEn.authErrorWrongCode), findsOneWidget);
    expect(Auth.user.value, isNull);

    expect(find.text(l10nEn.emailCodeResendIn(60)), findsOneWidget);
    await tap(tester, 'email_code_resend');
    expect(auth.calls.where((c) => c.startsWith('send')), hasLength(1));

    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    await tap(tester, 'email_code_resend');
    expect(auth.calls.where((c) => c.startsWith('send')), hasLength(2));
    expect(find.text(l10nEn.emailCodeResendIn(60)), findsOneWidget);
    expect(
      tester.widget<TextField>(key('email_code_field')).controller!.text,
      isEmpty,
    );
  });

  testWidgets('offline and too many tries stay on the address', (tester) async {
    await pump(tester);
    for (final (failure, text) in <(AppFailure, String)>[
      (const NetworkFailure(), l10nEn.errorNetwork),
      (
        const AuthFailure(AuthFailureReason.tooManyRequests),
        l10nEn.authErrorTooMany,
      ),
    ]) {
      auth.nextFailure = failure;
      await send(tester);
      expect(find.text(text), findsOneWidget);
      expect(key('email_code_field'), findsNothing);
    }
  });

  testWidgets('checks the address before asking for a code', (tester) async {
    await pump(tester);
    for (final email in ['', 'nope', "' OR 1=1 --", 'a b@c.d']) {
      await tester.enterText(key('email_code_email'), email);
      await tap(tester, 'email_code_send');
    }
    expect(auth.calls, isEmpty);
  });

  testWidgets('change email goes back; a password is one tap away', (
    tester,
  ) async {
    await pump(tester);
    await send(tester);
    await tap(tester, 'email_code_change');
    expect(key('email_code_email'), findsOneWidget);

    await tester.enterText(key('email_code_email'), 'ada@example.com');
    await tap(tester, 'email_code_password');
    expect(find.byType(SignInView), findsOneWidget);
    expect(
      tester.widget<TextField>(key('sign_in_email')).controller!.text,
      'ada@example.com',
    );
    await tap(tester, 'sign_in_use_code');
    expect(find.byType(EmailCodeView), findsOneWidget);
  });

  testWidgets('a pasted invite is kept for after signing in', (tester) async {
    await pump(tester, links: true);
    await tap(tester, 'sign_in_invite');
    await tester.enterText(key('invite_text'), 'not an invite');
    await tap(tester, 'invite_continue');
    expect(find.text(l10nEn.invitePasteNotFound), findsOneWidget);
    expect(PendingJoin.code, isNull);

    await tester.enterText(
      key('invite_text'),
      'Join us familystories://join/7K4QM9X',
    );
    await tap(tester, 'invite_continue');
    expect(PendingJoin.code, '7K4QM9X');
    expect(key('sign_in_invite_saved'), findsOneWidget);
  });

  testWidgets(
    'Android reads the clipboard only on tap; iOS never',
    (tester) async {
      var reads = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.getData') {
            reads++;
            return {'text': 'code 7K4-QM9X'};
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pump(tester, links: true, inviteOpen: true);
      expect(reads, 0);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await tap(tester, 'invite_paste');
        expect(reads, 1);
        expect(
          tester.widget<TextField>(key('invite_text')).controller!.text,
          'code 7K4-QM9X',
        );
      } else {
        expect(key('invite_paste'), findsNothing);
        expect(reads, 0);
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  for (final locale in ['en', 'ar']) {
    testWidgets('both steps are accessible in $locale', (tester) async {
      await pump(tester, links: true, locale: Locale(locale));
      await tester.expectAccessible();
      await send(tester);
      await tester.expectAccessible();
      expect(tester.takeException(), isNull);
    });

    testWidgets('both steps fit a narrow phone at 200 % in $locale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, links: true, inviteOpen: true, locale: Locale(locale));
      tester.view.physicalSize = const Size(320, 640) * 3;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        key('email_code_email'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await send(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
