import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

double _scale(WidgetTester t) =>
    t.widget<AnimatedScale>(find.byType(AnimatedScale).first).scale;

void main() {
  group('AppPressable', () {
    testWidgets('taps call back and the child shrinks while pressed', (
      t,
    ) async {
      var taps = 0;
      await t.pumpApp(
        Center(
          child: AppPressable(
            onTap: () => taps++,
            child: const SizedBox(width: 100, height: 60, child: Text('go')),
          ),
        ),
      );
      expect(_scale(t), 1);
      final gesture = await t.startGesture(t.getCenter(find.text('go')));
      await t.pump(AppMotion.fast);
      expect(_scale(t), lessThan(1));
      await gesture.up();
      await t.pumpAndSettle();
      expect(taps, 1);
      expect(_scale(t), 1);
    });

    testWidgets('disabled: no callback, no scale', (t) async {
      await t.pumpApp(
        const Center(
          child: AppPressable(
            onTap: null,
            child: SizedBox(width: 100, height: 60, child: Text('off')),
          ),
        ),
      );
      final gesture = await t.startGesture(t.getCenter(find.text('off')));
      await t.pump(AppMotion.fast);
      expect(_scale(t), 1);
      await gesture.up();
    });

    testWidgets('reduced motion: no scale', (t) async {
      await t.pumpApp(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(
            child: AppPressable(
              onTap: () {},
              child: const SizedBox(
                width: 100,
                height: 60,
                child: Text('calm'),
              ),
            ),
          ),
        ),
      );
      final gesture = await t.startGesture(t.getCenter(find.text('calm')));
      await t.pump(AppMotion.fast);
      expect(_scale(t), 1);
      await gesture.up();
    });
  });

  group('AppButton.text', () {
    testWidgets('tap calls back; target is at least 48 high', (t) async {
      var taps = 0;
      await t.pumpApp(
        Scaffold(
          body: Center(
            child: AppButton.text(label: 'Later', onPressed: () => taps++),
          ),
        ),
      );
      await t.tap(find.text('Later'));
      await t.pumpAndSettle();
      expect(taps, 1);
      expect(
        t.getSize(find.byType(AppButton)).height,
        greaterThanOrEqualTo(48),
      );
      await t.expectAccessible();
    });

    testWidgets('disabled does not call back', (t) async {
      await t.pumpApp(
        const Center(child: AppButton.text(label: 'Later', onPressed: null)),
      );
      await t.tap(find.text('Later'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(t.widget<AppPressable>(find.byType(AppPressable)).onTap, isNull);
    });

    testWidgets('destructive uses the error colour, default the primary', (
      t,
    ) async {
      await t.pumpApp(
        Column(
          children: [
            AppButton.text(label: 'Plain', onPressed: () {}),
            AppButton.text(
              label: 'Remove',
              destructive: true,
              onPressed: () {},
            ),
          ],
        ),
      );
      final scheme = Theme.of(t.element(find.text('Plain'))).colorScheme;
      expect(t.widget<Text>(find.text('Plain')).style?.color, scheme.primary);
      expect(t.widget<Text>(find.text('Remove')).style?.color, scheme.error);
    });
  });

  group('PlayPauseIcon', () {
    testWidgets('morphs from play to pause', (t) async {
      late BuildContext ctx;
      Widget icon({required bool playing}) => Builder(
        builder: (context) {
          ctx = context;
          return Center(child: PlayPauseIcon(playing: playing));
        },
      );
      await t.pumpApp(icon(playing: false));
      expect(find.byIcon(AdaptiveIcons.play(ctx)), findsOneWidget);
      await t.pumpApp(icon(playing: true));
      await t.pump(AppMotion.medium);
      await t.pump(AppMotion.medium);
      expect(find.byIcon(AdaptiveIcons.pause(ctx)), findsOneWidget);
      expect(find.byIcon(AdaptiveIcons.play(ctx)), findsNothing);
    });
  });

  group('PlayPauseIcon loading', () {
    testWidgets('shows a progress indicator and no glyph', (t) async {
      late BuildContext ctx;
      await t.pumpApp(
        Builder(
          builder: (context) {
            ctx = context;
            return const Center(
              child: PlayPauseIcon(playing: false, loading: true),
            );
          },
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(AdaptiveIcons.play(ctx)), findsNothing);
      expect(find.byIcon(AdaptiveIcons.pause(ctx)), findsNothing);
    });
  });

  group('StoryCard', () {
    testWidgets('isLoading shows the spinner and a loading tooltip', (t) async {
      await t.pumpApp(
        StoryCard(
          title: 'T',
          narratorName: 'Amina',
          duration: '1:00',
          isLoading: true,
          onOpen: () {},
          onPlay: () {},
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byTooltip(l10nEn.loading), findsOneWidget);
    });

    Widget card({required bool playing}) => StoryCard(
      title: 'T',
      narratorName: 'Amina',
      duration: '1:00',
      isPlaying: playing,
      onOpen: () {},
      onPlay: () {},
    );

    testWidgets('shows the play tooltip, then pause when playing', (t) async {
      await t.pumpApp(card(playing: false));
      expect(find.byTooltip(l10nEn.storyPlay), findsOneWidget);
      await t.pumpApp(card(playing: true));
      await t.pumpAndSettle();
      expect(find.byTooltip(l10nEn.storyPause), findsOneWidget);
    });
  });

  group('LoadingView', () {
    testWidgets('skeleton shows a SkeletonList with one label', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpApp(const LoadingView(skeleton: SkeletonKind.story));
      expect(find.byType(SkeletonList), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel(l10nEn.loading), findsOneWidget);
      handle.dispose();
    });

    testWidgets('default still shows the spinner', (t) async {
      await t.pumpApp(const LoadingView());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(SkeletonList), findsNothing);
    });

    testWidgets('row skeleton renders', (t) async {
      await t.pumpApp(const LoadingView(skeleton: SkeletonKind.row));
      expect(find.byType(SkeletonBox), findsWidgets);
    });
  });

  group('AppTextField', () {
    Widget field({
      TextEditingController? c,
      String? error,
      int? max,
      ValueChanged<String>? onChanged,
    }) => Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: AppTextField(
          label: 'Name',
          controller: c ?? TextEditingController(),
          errorText: error,
          maxLength: max,
          onChanged: onChanged,
        ),
      ),
    );

    testWidgets('shows label and error, is accessible', (t) async {
      await t.pumpApp(field(error: 'Required'));
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
      await t.expectAccessible();
    });

    testWidgets('typing calls onChanged', (t) async {
      String? seen;
      await t.pumpApp(field(onChanged: (v) => seen = v));
      await t.enterText(find.byType(TextField), 'Sitto');
      expect(seen, 'Sitto');
    });

    testWidgets('a huge paste is capped at maxLength', (t) async {
      final c = TextEditingController();
      await t.pumpApp(field(c: c, max: 200));
      await t.enterText(find.byType(TextField), 'x' * 5000);
      expect(c.text.length, 200);
    });

    testWidgets('renders in RTL', (t) async {
      await t.pumpApp(field(), locale: const Locale('ar'));
      expect(t.takeException(), isNull);
      expect(find.text('Name'), findsOneWidget);
    });
  });

  group('FadeSlideIn', () {
    double opacity(WidgetTester t) => t
        .widget<FadeTransition>(
          find
              .descendant(
                of: find.byType(FadeSlideIn),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;

    testWidgets('ends fully opaque and does not replay on rebuild', (t) async {
      Widget build(String label) => FadeSlideIn(index: 3, child: Text(label));
      await t.pumpApp(build('a'));
      expect(opacity(t), 0);
      await t.pumpAndSettle();
      expect(opacity(t), 1);
      await t.pumpApp(build('b'));
      expect(opacity(t), 1);
      expect(find.text('b'), findsOneWidget);
    });
  });
}
