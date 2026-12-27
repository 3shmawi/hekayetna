import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/story_feed_page.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:family_stories/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/demo.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Spec 19 in demo mode: report a story someone else recorded, delete one
  // of my photos, hide a member and show them again.
  testWidgets('safety: report, delete a photo, hide and show', (tester) async {
    await app.main();
    await settle(tester);
    await skipFirstLaunch(tester);
    final s = tester.element(find.byType(StoryFeedPage)).l10n;

    // The sample family has only my stories: add one by another member.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StoryFeedPage)),
    );
    await container
        .read(storyRepositoryProvider)
        .createStory(
          Story(
            id: '',
            spaceId: 'demo-space',
            title: 'The old radio (sample)',
            audioPath: 'demo/radio.m4a',
            durationSeconds: 60,
            visibility: StoryVisibility.family,
            createdBy: 'demo-uncle',
            createdAt: DateTime.now(),
          ),
        );
    container.invalidate(storyFeedProvider);
    await settle(tester);
    await beat(tester, 1500);

    // Report it.
    final card = find.text('The old radio (sample)').first;
    await tester.ensureVisible(card);
    await settle(tester);
    await tester.longPress(card);
    await settle(tester);
    await tester.tap(find.text('Open story'));
    await settle(tester);
    await beat(tester);
    await tester.tap(find.byTooltip(s.storyMore));
    await settle(tester);
    await tester.tap(find.byKey(const Key('story_report')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('report_reason_privacy')));
    await settle(tester);
    await beat(tester);
    await tester.ensureVisible(find.byKey(const Key('report_send')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('report_send')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(s.reportSent), findsOneWidget);
    await settle(tester);
    await tester.pageBack();
    await settle(tester);

    // Delete one of my photos.
    await tester.tap(find.text('Family').last);
    await settle(tester);
    await beat(tester);
    // People & members is behind the tree's button when the tree is shown.
    final manage = find.byKey(const Key('family_manage_button'));
    if (manage.evaluate().isNotEmpty) {
      await tester.tap(manage);
      await settle(tester);
    }
    await scrollToAndTap(
      tester,
      find.text('Sitto Amina (sample)').last,
      list: find.byType(Scrollable).last,
    );
    await beat(tester);
    final thumb = find.byKey(const Key('photo_thumb_photo-sample-1'));
    await scrollToAndTap(tester, thumb, list: find.byType(Scrollable).last);
    await beat(tester);
    await tester.ensureVisible(find.byKey(const Key('photo_delete')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('photo_delete')));
    await settle(tester);
    await beat(tester);
    await tester.tap(find.byKey(const Key('photo_delete_confirm')));
    await settle(tester);
    expect(thumb, findsNothing);
    await beat(tester);
    await tester.pageBack();
    await settle(tester);

    // Hide a member, then show them again.
    final menu = find.byKey(const Key('member_menu_m2'));
    await tester.ensureVisible(menu);
    await settle(tester);
    await tester.tap(menu);
    await settle(tester);
    await tester.tap(find.byKey(const Key('member_hide')));
    await settle(tester);
    await beat(tester);
    await tester.tap(find.byKey(const Key('hide_member_confirm')));
    await settle(tester);
    expect(find.textContaining(s.memberHidden), findsOneWidget);
    await beat(tester);
    await tester.tap(menu);
    await settle(tester);
    await tester.tap(find.byKey(const Key('member_show')));
    await settle(tester);
    expect(find.textContaining(s.memberHidden), findsNothing);
    await beat(tester, 1500);
  });
}
