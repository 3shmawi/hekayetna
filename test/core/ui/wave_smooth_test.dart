import 'dart:ui';

import 'package:family_stories/core/ui/audio_player_card.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

/// The scrubber's painter, as currently drawn.
WaveBars _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(find.byKey(const Key('waveform-scrubber')))
            .painter!
        as WaveBars;

Widget _card({
  required Duration position,
  bool playing = true,
  Duration total = const Duration(seconds: 100),
}) => AudioPlayerCard(
  subtitle: 'Told by Sitto',
  position: '0:00',
  duration: '1:40',
  positionExact: position,
  durationExact: total,
  isPlaying: playing,
  speed: '1×',
  onToggle: () {},
  onSeek: (_) {},
  onSpeed: () {},
  waveform: const [0.5, 0.8, 0.3, 0.9],
  seed: 's1',
);

void main() {
  testWidgets('a bar fills part-way, in both directions', (tester) async {
    // ScreenUtil (used for the bar gap) needs the app around it.
    await tester.pumpApp(const SizedBox());
    // 10 bars, progress 0.25: bars 0-1 played, bar 2 half played.
    final p = WaveBars(
      heights: List.filled(10, 0.5),
      played: const Color(0xFF00FF00),
      rest: const Color(0xFFFF0000),
      direction: TextDirection.ltr,
      progress: 0.25,
      barCount: 10,
    );
    // Painting must not throw for any progress, in either direction.
    for (final dir in TextDirection.values) {
      for (final prog in [0.0, 0.03, 0.25, 0.999, 1.0]) {
        WaveBars(
          heights: p.heights,
          played: p.played,
          rest: p.rest,
          direction: dir,
          progress: prog,
          barCount: 10,
        ).paint(Canvas(PictureRecorder()), const Size(200, 40));
      }
    }
  });

  testWidgets('uses the exact position, not whole seconds', (tester) async {
    await tester.pumpApp(
      _card(position: const Duration(milliseconds: 25500), playing: false),
    );
    expect(_painter(tester).progress, closeTo(0.255, 0.0001));
  });

  testWidgets('glides forward every frame while playing', (tester) async {
    await tester.pumpApp(_card(position: const Duration(seconds: 10)));
    final start = _painter(tester).progress!;
    await tester.pump(const Duration(milliseconds: 100));
    final a = _painter(tester).progress!;
    await tester.pump(const Duration(milliseconds: 100));
    final b = _painter(tester).progress!;
    // 100 ms of a 100 s story is 0.001 of the bar.
    expect(a, greaterThan(start));
    expect(b, greaterThan(a));
    expect(b - start, closeTo(0.002, 0.0006));
    // Never more than a second ahead of the last real position.
    await tester.pump(const Duration(seconds: 5));
    expect(_painter(tester).progress, closeTo(0.11, 0.0001));
    // ...and it stops ticking there until the player reports again.
    expect(tester.hasRunningAnimations, isFalse);
    // A new real position resets the glide to it.
    await tester.pumpApp(_card(position: const Duration(seconds: 50)));
    expect(_painter(tester).progress, closeTo(0.5, 0.002));
    // Paused: it stays put, and nothing keeps ticking.
    await tester.pumpApp(
      _card(position: const Duration(seconds: 50), playing: false),
    );
    final paused = _painter(tester).progress!;
    await tester.pump(const Duration(seconds: 1));
    expect(_painter(tester).progress, paused);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion: no gliding', (tester) async {
    await tester.pumpApp(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _card(position: const Duration(seconds: 10)),
      ),
    );
    final start = _painter(tester).progress!;
    await tester.pump(const Duration(milliseconds: 500));
    expect(_painter(tester).progress, start);
  });
}
