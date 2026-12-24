import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/domain/memory_link.dart';
import 'package:family_stories/features/memories/presentation/memory_actions.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// `/memories/<kind>/<id>`: finds what the link names among what this member
/// may open, and goes there. Anything else goes Home, saying nothing.
class MemoryRoutePage extends ConsumerStatefulWidget {
  const MemoryRoutePage({required this.link, super.key});

  final MemoryLink link;

  @override
  ConsumerState<MemoryRoutePage> createState() => _MemoryRoutePageState();
}

class _MemoryRoutePageState extends ConsumerState<MemoryRoutePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_open()));
  }

  @override
  void didUpdateWidget(MemoryRoutePage old) {
    super.didUpdateWidget(old);
    if (old.link != widget.link) unawaited(_open());
  }

  Future<void> _open() async {
    void Function()? go;
    try {
      if (await ref.read(memoriesEnabledProvider.future)) go = await _find();
    } on Object {
      // Unreadable is the same as not there.
    }
    if (!mounted) return;
    (go ?? () => context.go(AppRoutes.home))();
  }

  Future<void Function()?> _find() async {
    final (:kind, :id) = widget.link;
    switch (kind) {
      case MemoryKind.onThisDay ||
          MemoryKind.toldAboutThisTime ||
          MemoryKind.notHeard:
        final result = await ref.read(storyRepositoryProvider).getStory(id);
        if (result case Success(value: != null)) {
          return () => context.go(AppRoutes.storyDetail(id));
        }
      case MemoryKind.anniversary || MemoryKind.birthday:
        final space = await ref.read(currentSpaceProvider.future);
        if (space == null) return null;
        final result = await ref
            .read(familyRepositoryProvider)
            .listPersons(space.id);
        final person = switch (result) {
          Success(:final value) => value.where((p) => p.id == id).firstOrNull,
          _ => null,
        };
        if (person == null) return null;
        final passed = isRemembered(person);
        if (kind == MemoryKind.anniversary && !passed) return null;
        if (passed) return () => context.go(AppRoutes.personDetail(person.id));
        if (person.birthDate == null) return null;
        return () => recordWith(
          context,
          ref,
          personId: person.id,
          topic: kBirthdayTopic,
        );
      case MemoryKind.question:
        if (!await ref.read(interviewPromptsEnabledProvider.future)) {
          return null;
        }
        final prompt = (await ref.read(promptLibraryProvider.future)).byId(id);
        if (prompt == null) return null;
        return () => context.go(
          Uri(
            path: AppRoutes.record,
            queryParameters: {'topic': prompt.topic, 'prompt': prompt.id},
          ).toString(),
        );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => const AppScaffold(body: LoadingView());
}
