import 'package:family_stories/features/stories/presentation/story_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/push_app.dart';
import 'helpers/demo.dart';

/// Spec 17's main flow, with a fake push service and server (there is no
/// Firebase project yet): a story is shared while the app is open, the
/// message appears in the app, and its button opens the story.
///
///   flutter test integration_test/push_test.dart --flavor dev \
///     --dart-define-from-file=env/dev.json
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a shared story is announced and opened', (tester) async {
    final app = PushApp();
    await app.setUp();
    await app.pump(tester);
    await beat(tester);
    expect(app.server.rows, hasLength(1));

    app.client.shown.add({'type': 'new_story', 'story_id': kPushedStory});
    await tester.pump(const Duration(seconds: 1));
    await beat(tester);
    await tester.tap(find.byKey(const Key('app_message_action')));
    await app.settle(tester);
    await beat(tester);

    expect(find.byType(StoryPage), findsOneWidget);
  });
}
