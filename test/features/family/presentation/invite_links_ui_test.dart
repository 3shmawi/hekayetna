import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/invite_actions.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/presentation/invite_page.dart';
import 'package:family_stories/features/family/presentation/join_entry_screen.dart';
import 'package:family_stories/features/family/presentation/join_screen.dart';
import 'package:family_stories/features/stories/presentation/no_space_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_app.dart';

class _Actions implements InviteActions {
  bool whatsAppOpens = true;
  final whatsapp = <String>[];
  final shared = <String>[];
  final copied = <String>[];

  @override
  Future<bool> openWhatsApp(String text) async {
    whatsapp.add(text);
    return whatsAppOpens;
  }

  @override
  Future<void> share(String text) async => shared.add(text);
  @override
  Future<void> copy(String text) async => copied.add(text);
}

class _Offline extends DemoFamilyRepository {
  bool online = false;

  @override
  Future<Result<FamilyPreview>> previewFamily(String inviteCode) async => online
      ? const Success(FamilyPreview(name: 'F', memberCount: 2))
      : const Failed(NetworkFailure());
}

Widget _page(_Actions actions, {String? host}) => ProviderScope(
  overrides: [inviteActionsProvider.overrideWithValue(actions)],
  child: InvitePage(
    familyName: 'Ashmawy',
    shortCode: const ShortInviteCode('7K4QM9X'),
    isOwner: false,
    onRotate: () async => null,
    webHost: host,
  ),
);

Finder _key(String value) => find.byKey(Key(value));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets('$locale, a website: the https link everywhere', (t) async {
      final actions = _Actions();
      await t.pumpApp(
        _page(actions, host: 'hekayetna.app'),
        locale: Locale(locale),
      );
      // The link travels in the message and the clipboard, not on screen.
      expect(find.textContaining('hekayetna.app'), findsNothing);
      expect(find.text('7K4-QM9X'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      await t.expectAccessible();

      await _tap(t, 'invite_whatsapp');
      await _tap(t, 'invite_copy_link');
      await _tap(t, 'invite_copy_code');
      expect(
        actions.whatsapp.single,
        contains('https://hekayetna.app/j/7K4QM9X'),
      );
      expect(actions.whatsapp.single, isNot(contains('familystories:')));
      expect(actions.copied, ['https://hekayetna.app/j/7K4QM9X', '7K4QM9X']);
      await _tap(t, 'invite_show_qr');
      expect(find.byType(QrImageView), findsOneWidget);
      await t.pumpAndSettle(const Duration(seconds: 5));
    });
  }

  testWidgets('no website: the message carries the code, no placeholder link', (
    t,
  ) async {
    final actions = _Actions()..whatsAppOpens = false;
    await t.pumpApp(_page(actions, host: 'example.com'));
    expect(find.text('7K4-QM9X'), findsOneWidget);
    await _tap(t, 'invite_whatsapp');
    await _tap(t, 'invite_copy_link');
    await _tap(t, 'invite_share_other');
    final message = l10nEn.inviteMessageCode('7K4-QM9X');
    // WhatsApp did not open, so the share sheet did.
    expect(actions.shared, [message, message]);
    expect(actions.copied.single, message);
    expect(message, isNot(contains('example.com')));
    await t.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('the sheet fits 200 % text on a narrow phone', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpApp(_page(_Actions(), host: 'hekayetna.app'));
    t.view.physicalSize = const Size(320, 640) * 3;
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      _key('invite_copy_code'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('the join entry screen is accessible', (t) async {
    await t.pumpApp(const JoinEntryScreen());
    await t.expectAccessible();
    await t.pumpApp(const JoinEntryScreen(), locale: const Locale('ar'));
    await t.expectAccessible();
  });

  testWidgets('the first-run screen takes a whole message', (t) async {
    final joined = <String>[];
    await t.pumpApp(
      Scaffold(
        body: NoSpaceView(
          pasteInvite: true,
          onCreate: (_) async => const Failed(NetworkFailure()),
          onJoin: (code) async {
            joined.add(code);
            return const Failed(NetworkFailure());
          },
        ),
      ),
    );
    await t.scrollUntilVisible(
      _key('invite_continue'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.enterText(_key('invite_text'), 'junk');
    await _tap(t, 'invite_continue');
    expect(joined, isEmpty);
    await t.enterText(_key('invite_text'), 'كود الدعوة: 7K4-QM9X');
    await _tap(t, 'invite_continue');
    expect(joined, ['7K4QM9X']);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('offline, a good invite offers Retry and is not lost', (t) async {
    SharedPreferences.setMockInitialValues({});
    PendingJoin.load(await SharedPreferences.getInstance(), enabled: true);
    addTearDown(PendingJoin.reset);
    PendingJoin.save(const ShortInviteCode('7K4QM9X'));
    final repo = _Offline();
    await t.pumpApp(
      ProviderScope(
        overrides: [familyRepositoryProvider.overrideWithValue(repo)],
        child: const JoinScreen(rawCode: '7K4QM9X'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text(l10nEn.errorNetwork), findsOneWidget);
    expect(find.text(l10nEn.joinInvalid), findsNothing);
    expect(PendingJoin.code, '7K4QM9X');

    repo.online = true;
    await t.tap(find.text(l10nEn.retry));
    await t.pumpAndSettle();
    expect(find.text(l10nEn.joinConfirmButton), findsOneWidget);
  });
}
