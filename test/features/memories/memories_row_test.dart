import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/presentation/memories_row.dart';
import 'package:family_stories/features/memories/presentation/memory_copy.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/remembrance.dart';

List<MemoryCardData> _cards(Locale locale) {
  final s = lookupAppLocalizations(locale);
  const names = {'giddu': 'Giddu Mahmoud'};
  return [
    for (final m in [
      Memory(
        kind: MemoryKind.onThisDay,
        id: 's1',
        story: story('s1', title: 'The first Om Ali, a very long title indeed'),
        years: 1,
      ),
      Memory(kind: MemoryKind.birthday, id: 'giddu', person: giddu),
    ])
      memoryCard(s, locale, m, names),
  ];
}

void main() {
  final opened = <String>[];
  final hidden = <String>[];
  final fewer = <String>[];
  final shown = <String>[];

  setUp(() {
    for (final list in [opened, hidden, fewer, shown]) {
      list.clear();
    }
  });

  Widget row(Locale locale) => AppScaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: MemoriesRow(
        cards: _cards(locale),
        onOpen: (c) => opened.add(c.memory.key),
        onHide: (c) => hidden.add(c.memory.key),
        onFewer: (c) => fewer.add(c.memory.key),
        onShown: (c) => shown.add(c.memory.key),
      ),
    ),
  );

  testWidgets('cards say what they are, open on tap, and are accessible', (
    tester,
  ) async {
    await tester.pumpApp(row(const Locale('en')));
    await tester.pump();

    expect(find.text('A year ago today'), findsOneWidget);
    expect(find.text("Giddu Mahmoud's birthday"), findsOneWidget);
    expect(find.text('Ask him about his childhood'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'A year ago today: The first Om Ali, a very long title indeed, '
        'told by Giddu Mahmoud. Play',
      ),
      findsOneWidget,
    );
    expect(shown, ['on_this_day:s1', 'birthday:giddu']);

    await tester.tap(find.text('A year ago today'));
    expect(opened, ['on_this_day:s1']);
    await tester.expectAccessible();
  });

  testWidgets('long press offers hide and fewer', (tester) async {
    await tester.pumpApp(row(const Locale('en')));

    await tester.longPress(find.text('A year ago today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide this memory'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text("Giddu Mahmoud's birthday"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fewer like this'));
    await tester.pumpAndSettle();

    expect(hidden, ['on_this_day:s1']);
    expect(fewer, ['birthday:giddu']);
    expect(opened, isEmpty);
  });

  testWidgets('the same choices as screen reader actions', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpApp(row(const Locale('en')));

    final node = tester.getSemantics(
      find.byKey(const Key('memory_on_this_day:s1')),
    );
    final actions = node.getSemanticsData().customSemanticsActionIds!;
    for (final id in actions) {
      tester.binding.rootPipelineOwner.semanticsOwner;
      node.owner!.performAction(node.id, SemanticsAction.customAction, id);
    }

    expect(hidden, ['on_this_day:s1']);
    expect(fewer, ['on_this_day:s1']);
    handle.dispose();
  });

  testWidgets('Arabic, large text: no overflow', (tester) async {
    await tester.pumpApp(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: row(const Locale('ar')),
        ),
      ),
      locale: const Locale('ar'),
    );
    await tester.pumpAndSettle();

    expect(find.text('من سنة زي النهارده'), findsOneWidget);
    expect(find.text('اسألوه عن طفولته'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('copy is gender-aware with a neutral fallback', () {
    const en = Locale('en');
    final s = lookupAppLocalizations(en);

    final card = memoryCard(
      s,
      en,
      Memory(
        kind: MemoryKind.birthday,
        id: 'x',
        person: remembered(gender: null),
      ),
      const {},
    );

    expect(card.title, 'Ask about their childhood');
  });

  group('notification words', () {
    const en = Locale('en');
    final s = lookupAppLocalizations(en);
    final memories = [
      Memory(
        kind: MemoryKind.onThisDay,
        id: 's1',
        story: story('s1', title: 'Secret title'),
        years: 2,
      ),
      Memory(kind: MemoryKind.anniversary, id: 'giddu', person: giddu),
    ];
    const names = {'giddu': 'Giddu Mahmoud'};

    test('no names or titles by default', () {
      expect(
        [
          for (final m in memories)
            reminderBody(s, en, m, names, withNames: false),
        ],
        [
          'A family memory from 2 years ago',
          'A family memory to remember today',
        ],
      );
    });

    test('names, never titles, when asked for', () {
      expect(
        [
          for (final m in memories)
            reminderBody(s, en, m, names, withNames: true),
        ],
        [
          "Hear Giddu Mahmoud's story from 2 years ago",
          'Remembering Giddu Mahmoud today',
        ],
      );
    });
  });
}
