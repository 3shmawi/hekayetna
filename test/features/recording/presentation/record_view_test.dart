import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/recording/presentation/record_view.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

final Finder _close = find.byType(AppCircleButton);
final Finder _who = find.byKey(const Key('record_who'));
final Finder _topic = find.byKey(const Key('record_topic_chip'));
final Finder _chevron = find.byWidgetPredicate(
  (w) => w is Icon && w.icon == Icons.expand_more,
);

RecordView _view({
  RecordButtonState state = RecordButtonState.idle,
  bool canFinish = false,
  String? prompt = 'What is your earliest memory?',
  List<double> levels = const [],
  VoidCallback? onDone,
  VoidCallback? onToggle,
  VoidCallback? onNarrator,
  VoidCallback? onTopic,
  VoidCallback? onClose,
  VoidCallback? onMore,
  VoidCallback? onUpload,
  bool uploading = false,
  String? narrator = 'Sitto',
  bool isWoman = false,
  String? topic,
}) => RecordView(
  buttonState: state,
  elapsed: const Duration(minutes: 1, seconds: 5),
  levels: levels,
  narratorName: narrator,
  narratorIsWoman: isWoman,
  topicLabel: topic,
  draftSaved: true,
  canFinish: canFinish,
  promptText: prompt,
  onDifferentQuestion: () {},
  onMoreQuestions: onMore,
  onClose: onClose ?? () {},
  onToggle: onToggle ?? () {},
  onPickNarrator: onNarrator ?? () {},
  onPickTopic: onTopic ?? () {},
  onDone: onDone ?? () {},
  onUpload: onUpload,
  uploading: uploading,
);

void main() {
  testWidgets('a chosen topic drops the tag icon, unless text is enlarged', (
    tester,
  ) async {
    final tag = find.descendant(
      of: _topic,
      matching: find.byIcon(Icons.sell_outlined),
    );
    await tester.pumpApp(_view());
    expect(tag, findsOneWidget);
    await tester.pumpApp(_view(topic: 'Childhood'));
    expect(tag, findsNothing);
    expect(find.text('Childhood'), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tag, findsOneWidget);
    expect(find.text('Childhood'), findsNothing);
    expect(tester.getSize(_topic).height, greaterThanOrEqualTo(48));
  });

  testWidgets('Upload a recording: offered before a take, not during one', (
    tester,
  ) async {
    var uploads = 0;
    await tester.pumpApp(_view(onUpload: () => uploads++));
    final button = find.byKey(const Key('record_upload_button'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(find.text('Upload a recording'), findsOneWidget);
    await tester.tap(button);
    expect(uploads, 1);

    for (final state in [
      RecordButtonState.recording,
      RecordButtonState.paused,
    ]) {
      await tester.pumpApp(_view(state: state, onUpload: () => uploads++));
      expect(button, findsNothing, reason: state.name);
    }

    // Not wired: no button.
    await tester.pumpApp(_view());
    expect(button, findsNothing);
  });

  testWidgets('Upload is disabled while a picked file is being prepared', (
    tester,
  ) async {
    var uploads = 0;
    await tester.pumpApp(_view(onUpload: () => uploads++, uploading: true));
    final button = find.byKey(const Key('record_upload_button'));
    await tester.ensureVisible(button);
    // The busy spinner keeps animating: pump once, never settle.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(button, warnIfMissed: false);
    expect(uploads, 0);
  });

  testWidgets('Questions to ask link: shown idle only when wired (spec 07)', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpApp(_view());
    expect(find.text('Questions to ask'), findsNothing);

    await tester.pumpApp(_view(onMore: () => opened++));
    await tester.tap(find.text('Questions to ask'));
    expect(opened, 1);

    await tester.pumpApp(
      _view(state: RecordButtonState.recording, onMore: () => opened++),
    );
    expect(find.text('Questions to ask'), findsNothing);
  });

  testWidgets('AC-3: Done appears only once something is recorded', (
    tester,
  ) async {
    var done = 0;
    await tester.pumpApp(_view(onDone: () => done++));
    expect(find.text('Done'), findsNothing);

    await tester.pumpApp(_view(canFinish: true, onDone: () => done++));
    await tester.tap(find.text('Done'));
    expect(done, 1);
  });

  testWidgets('shows the draft line, narrator, timer and status', (
    tester,
  ) async {
    await tester.pumpApp(_view(state: RecordButtonState.paused));
    expect(find.text('Draft saved'), findsOneWidget);
    expect(find.text('Sitto'), findsOneWidget);
    expect(find.text('Telling the story'), findsNothing);
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
  });

  testWidgets('the prompt card hides when prompts are off', (tester) async {
    await tester.pumpApp(_view());
    expect(find.text('What is your earliest memory?'), findsOneWidget);
    await tester.pumpApp(_view(prompt: null));
    expect(find.text('What is your earliest memory?'), findsNothing);
    expect(find.text('Ask her / him'), findsNothing);
  });

  testWidgets('who, topic, record and close call back', (tester) async {
    final calls = <String>[];
    await tester.pumpApp(
      _view(
        onNarrator: () => calls.add('narrator'),
        onTopic: () => calls.add('topic'),
        onToggle: () => calls.add('toggle'),
        onClose: () => calls.add('close'),
      ),
    );
    await tester.tap(find.text('Sitto'));
    await tester.tap(find.text('Topic'));
    await tester.tap(find.byType(RecordButton));
    await tester.tap(find.byTooltip('Close, the draft is kept'));
    expect(calls, ['narrator', 'topic', 'toggle', 'close']);
  });

  testWidgets(
    'the level meter always has all its bars and reduce motion adds none',
    (tester) async {
      await tester.pumpApp(
        _view(state: RecordButtonState.recording, levels: List.filled(35, 0.5)),
      );
      final bars = find.descendant(
        of: find.bySemanticsLabel('Sound level'),
        matching: find.byType(Container),
      );
      expect(bars, findsNWidgets(kLevelBars));
      expect(find.byType(AnimatedContainer), findsNothing);
    },
  );

  testWidgets('a pause note explains why the take paused', (tester) async {
    await tester.pumpApp(
      RecordView(
        buttonState: RecordButtonState.paused,
        elapsed: Duration.zero,
        levels: const [],
        narratorName: null,
        draftSaved: false,
        canFinish: true,
        note: 'Paused because a call came in. Tap to continue.',
        onClose: () {},
        onToggle: () {},
        onPickNarrator: () {},
        onPickTopic: () {},
        onDone: () {},
      ),
    );
    expect(find.textContaining('a call came in'), findsOneWidget);
    expect(find.text('Draft saved'), findsNothing);
    expect(find.text('Who is telling?'), findsOneWidget);
    expect(find.text('Choose'), findsOneWidget);
  });

  testWidgets('accessible in light mode', (tester) async {
    await tester.pumpApp(_view(canFinish: true));
    await tester.expectAccessible();
    await tester.pumpApp(_view(onUpload: () {}));
    await tester.expectAccessible();
  });

  testWidgets('before a take: who and topic, both tappable', (tester) async {
    final calls = <String>[];
    await tester.pumpApp(
      _view(
        onNarrator: () => calls.add('narrator'),
        onTopic: () => calls.add('topic'),
      ),
    );
    expect(find.text('Telling the story'), findsOneWidget);
    // A draft line only belongs to a paused take.
    expect(find.text('Draft saved'), findsNothing);
    expect(_chevron, findsOneWidget);
    expect(find.byType(AppChip), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('Change who is telling(.|\n)*Sitto')),
      findsOneWidget,
    );
    await tester.tap(_who);
    await tester.tap(_topic);
    expect(calls, ['narrator', 'topic']);
  });

  testWidgets('during a take: no topic, and the narrator is fixed', (
    tester,
  ) async {
    var picks = 0;
    for (final view in [
      _view(state: RecordButtonState.recording, onNarrator: () => picks++),
      _view(state: RecordButtonState.paused, onNarrator: () => picks++),
      _view(canFinish: true, onNarrator: () => picks++),
    ]) {
      await tester.pumpApp(view);
      expect(_topic, findsNothing);
      expect(_chevron, findsNothing);
      expect(find.text('Sitto'), findsOneWidget);
      await tester.tap(_who);
      expect(picks, 0);
    }
  });

  testWidgets('nobody chosen: Choose, tappable also during a take', (
    tester,
  ) async {
    var picks = 0;
    for (final state in RecordButtonState.values) {
      await tester.pumpApp(
        _view(state: state, narrator: null, onNarrator: () => picks++),
      );
      expect(find.text('Who is telling?'), findsOneWidget);
      expect(find.text('Draft saved'), findsNothing);
      expect(_chevron, findsOneWidget);
      await tester.tap(find.text('Choose'));
    }
    expect(picks, RecordButtonState.values.length);
  });

  testWidgets('Arabic words it for a woman and for anyone else', (
    tester,
  ) async {
    const ar = Locale('ar');
    await tester.pumpApp(_view(isWoman: true), locale: ar);
    expect(find.text('بتحكي'), findsOneWidget);
    await tester.pumpApp(_view(), locale: ar);
    expect(find.text('بيحكي'), findsOneWidget);
  });

  testWidgets('the header keeps its height in every state', (tester) async {
    await tester.pumpApp(_view());
    final before = tester.getRect(_who);
    for (final view in [
      _view(state: RecordButtonState.recording),
      _view(state: RecordButtonState.paused),
      _view(state: RecordButtonState.recording, narrator: null),
    ]) {
      await tester.pumpApp(view);
      final rect = tester.getRect(_who);
      expect(rect.top, before.top);
      expect(rect.height, before.height);
    }
  });

  testWidgets('close, who and topic are at least 48 high', (tester) async {
    await tester.pumpApp(_view());
    for (final finder in [_close, _who, _topic]) {
      expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('long name and topic fit 320 wide at text x$scale', (
      tester,
    ) async {
      final view = Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: _view(
            narrator: 'Sitto Amina Abdelrahman El-Sayed Mohamed',
            topic: 'A very long topic label that cannot fit',
          ),
        ),
      );
      await tester.pumpApp(view);
      // pumpApp sets its own view size, so shrink it afterwards.
      tester.view.physicalSize = const Size(320, 640) * 3;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Enlarged text: the pill is its icon, named by its tooltip.
      expect(
        find.text('A very long topic label that cannot fit'),
        scale == 1.0 ? findsOneWidget : findsNothing,
      );
      for (final finder in [_close, _who, _topic]) {
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        expect(rect.height, greaterThanOrEqualTo(48));
      }
    });
  }

  testWidgets('accessible during a take and with nobody chosen', (
    tester,
  ) async {
    await tester.pumpApp(_view(state: RecordButtonState.paused));
    await tester.expectAccessible();
    await tester.pumpApp(_view(narrator: null));
    await tester.expectAccessible();
  });

  testWidgets('the upload button makes way for Done', (tester) async {
    await tester.pumpApp(_view(onUpload: () {}, canFinish: true));
    expect(find.byKey(const Key('record_upload_button')), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  group('the record button is on screen without scrolling', () {
    for (final size in const [Size(375, 667), Size(320, 568)]) {
      for (final locale in ['en', 'ar']) {
        for (final scale in [1.0, 1.6]) {
          for (final inset in [0.0, 160.0]) {
            testWidgets('$size $locale x$scale bottom $inset', (tester) async {
              await _fits(tester, size, locale, scale, inset);
            });
          }
        }
      }
    }
  });
}

/// Every state of a full screen (long question, follow-up, narrator, topic,
/// upload) keeps the record button whole, on screen and tappable.
Future<void> _fits(
  WidgetTester tester,
  Size size,
  String locale,
  double scale,
  double inset,
) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = FakeViewPadding(top: 40, bottom: inset * 2)
    ..viewPadding = FakeViewPadding(top: 40, bottom: inset * 2);
  addTearDown(tester.view.reset);
  final s = locale == 'ar' ? l10nAr : l10nEn;
  for (final state in RecordButtonState.values) {
    var toggles = 0;
    final take = state != RecordButtonState.idle;
    await tester.pumpWidget(
      ScreenUtilInit(
        key: ValueKey(state),
        designSize: AppDimens.designSize,
        builder: (context, _) => MaterialApp(
          locale: Locale(locale),
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: RecordView(
            buttonState: state,
            elapsed: const Duration(minutes: 2, seconds: 14),
            levels: const [0.4, 0.8],
            narratorName: 'Sitto Amina Abdelrahman',
            draftSaved: take,
            canFinish: take,
            topicLabel: s.topicShort_childhood_first_home,
            promptText: '${s.recordPrompt1} ${s.recordPrompt1}',
            promptFollowUp: '${s.recordPrompt1} ${s.recordPrompt1}',
            note: state == RecordButtonState.paused
                ? s.recordPausedInterrupted
                : null,
            onDifferentQuestion: () {},
            onMoreQuestions: () {},
            onUpload: () {},
            onClose: () {},
            onToggle: () => toggles++,
            onPickNarrator: () {},
            onPickTopic: () {},
            onDone: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final reason = state.name;
    expect(tester.takeException(), isNull, reason: reason);
    final button = find.byType(RecordButton);
    final rect = tester.getRect(button);
    expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
    expect(rect.bottom, lessThanOrEqualTo(size.height - inset), reason: reason);
    expect(button.hitTestable(), findsOneWidget, reason: reason);
    await tester.tap(button);
    expect(toggles, 1, reason: reason);
    final done = find.text(s.done);
    expect(done, take ? findsOneWidget : findsNothing, reason: reason);
    if (take) {
      expect(done.hitTestable(), findsOneWidget, reason: reason);
    }
  }
}
