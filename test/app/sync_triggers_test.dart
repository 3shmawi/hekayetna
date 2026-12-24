import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/sync_triggers.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/router/app_router.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';
import '../helpers/sync_fakes.dart';

void main() {
  late LocalStore store;
  late FakeSyncRemote remote;
  late StreamController<bool> online;
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester, {bool localFirst = true}) async {
    tester.view
      ..physicalSize = const Size(1125, 2436)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    store = memoryStore();
    remote = FakeSyncRemote()..put(RowKind.story, storyRow('s1'));
    online = StreamController<bool>.broadcast();
    var listenedOnline = false;
    container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(localFirst ? store : null),
        syncRemoteProvider.overrideWithValue(remote),
        currentUserIdProvider.overrideWithValue('u1'),
        onlineProvider.overrideWith((ref) {
          listenedOnline = true;
          return online.stream;
        }),
      ],
    );
    addTearDown(() {
      expect(listenedOnline, localFirst);
      container.dispose();
      unawaited(online.close());
      unawaited(store.close());
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ScreenUtilInit(
          designSize: AppDimens.designSize,
          builder: (context, _) => MaterialApp(
            navigatorKey: rootNavigatorKey,
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => SyncTriggers(child: child!),
            home: const Scaffold(body: Text('home')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('syncs after the first frame and on resume', (tester) async {
    await pump(tester);
    expect(remote.pulls, 1);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(remote.pulls, 2);
  });

  testWidgets('syncs when the connection comes back', (tester) async {
    await pump(tester);

    online.add(true);
    await tester.pumpAndSettle();
    online.add(false);
    await tester.pumpAndSettle();
    expect(remote.pulls, 1);
    online.add(true);
    await tester.pumpAndSettle();

    expect(remote.pulls, 2);
  });

  testWidgets('does nothing without an engine', (tester) async {
    await pump(tester, localFirst: false);

    expect(remote.pulls, 0);
    expect(find.text('home'), findsOneWidget);
  });

  Future<void> refuse(WidgetTester tester, JsonMap payload) async {
    remote.pushError = (_) => const UnauthorizedFailure();
    final engine = container.read(syncEngineProvider)!;
    unawaited(
      store.change(
        OutboxOp(
          type: OpType.storyUpdate,
          rowKind: RowKind.story,
          rowId: 's1',
          payload: payload,
        ),
        spaceId: 'sp',
        body: payload,
      ),
    );
    await tester.pump();
    unawaited(engine.sync());
    // Not pumpAndSettle: the message fades out on its own after a while.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('tells about a refused change and can try again', (tester) async {
    await pump(tester);

    await refuse(tester, {...storyRow('s1'), 'title': 'Mine'});

    expect(find.text(l10nEn.changeNotSaved('Mine')), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    remote.pushError = null;
    await tester.tap(find.text(l10nEn.retry));
    await tester.pumpAndSettle();

    expect(remote.pushed.single.payload['title'], 'Mine');
    expect(find.text(l10nEn.changeNotSaved('Mine')), findsNothing);
  });

  testWidgets('a change without a name gets the general message', (
    tester,
  ) async {
    await pump(tester);

    await refuse(tester, {...storyRow('s1'), 'title': ''});

    expect(find.text(l10nEn.changeNotSavedGeneric), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
