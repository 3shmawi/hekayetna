import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/recording/presentation/continue_recording_screen.dart';
import 'package:family_stories/features/recording/presentation/mic_permission.dart';
import 'package:family_stories/features/recording/presentation/record_view.dart';
import 'package:family_stories/features/recording/presentation/send_story_sheet.dart';
import 'package:family_stories/features/recording/presentation/upload_recording.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Recording screen behavior: wires the recorder, the family's people and
/// the settings into [RecordView]. Every take is on disk and indexed as a
/// private draft from the first second; leaving never loses it.
class RecordPage extends ConsumerStatefulWidget {
  const RecordPage({this.topic, this.promptId, this.about, super.key});

  /// Set when opened from "Questions to ask" (spec 07): the topic and the
  /// question to show. Ignored unless the prompts flag is on.
  final String? topic;
  final String? promptId;

  /// Set by "Add a memory" (spec 09): the person the story is about. Used
  /// only with the flag on and only for a remembered person of the family.
  final String? about;

  @override
  ConsumerState<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends ConsumerState<RecordPage> {
  String? _picked;
  bool _pickedByUser = false;

  /// The memory asked for (a person id, not yet checked), and the one the
  /// running or paused take was started with.
  String? _about;
  String? _takeAbout;

  /// The narrator picked while recording a memory. Kept apart from the
  /// remembered narrator: a memory starts with "me".
  String? _memoryNarrator;

  bool get _promptsOn =>
      ref.read(interviewPromptsEnabledProvider).value ?? false;

  /// The topic in use: the user's pick, else (flag on only) the one the
  /// "Questions to ask" screen sent. With the flag off a query is ignored.
  String? get _topic {
    if (_pickedByUser) return _picked;
    if (_memoryActive) return kMemoryTopic;
    final t = widget.topic;
    return _promptsOn && t != null && kStoryTopics.contains(t) ? t : null;
  }

  bool get _remembranceOn =>
      ref.read(remembranceEnabledProvider).value ?? false;

  /// The memory asked for names a remembered person of this family.
  bool get _memoryActive {
    final space = ref.read(currentSpaceProvider).value;
    if (_about == null || space == null) return false;
    final persons = ref.read(personsProvider(space.id)).value;
    return _remembered(_about, persons ?? const []) != null;
  }

  /// [id] as a person a memory can be about: someone who passed, in this
  /// family, with the flag on.
  Person? _remembered(String? id, List<Person> persons) =>
      id == null || !_remembranceOn
      ? null
      : persons.where((p) => p.id == id && isRemembered(p)).firstOrNull;

  /// The signed-in member's own person, when linked.
  String? _myPersonId(List<FamilyMember> members) {
    final uid = ref.read(currentUserIdProvider);
    return members.where((m) => m.userId == uid).firstOrNull?.personId;
  }

  void _adoptAbout(String? about) {
    if (about == null) return;
    _about = about;
    _memoryNarrator = null;
    // The memory brings its own topic.
    _pickedByUser = false;
    _picked = null;
  }

  /// Forgets the memory asked for, and takes it out of the address so asking
  /// again works.
  void _clearMemory() {
    if (_about == null) return;
    setState(() {
      _about = null;
      _memoryNarrator = null;
    });
    GoRouter.maybeOf(context)?.go(AppRoutes.record);
  }

  @override
  void didUpdateWidget(RecordPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.about != oldWidget.about) _adoptAbout(widget.about);
  }

  /// The question opened from "Questions to ask", only with the flag on and
  /// only if it exists in the library.
  InterviewPrompt? get _openedPrompt {
    final id = widget.promptId;
    if (id == null || !_promptsOn) return null;
    return ref.read(promptLibraryProvider).value?.byId(id);
  }

  String? _currentDraftId;
  StreamSubscription<RecorderState>? _stateSub;
  String? _shownError;
  bool _checkedDrafts = false;
  int _promptIndex = 0;
  final List<double> _levels = [];
  StreamSubscription<double>? _levelSub;

  @override
  void initState() {
    super.initState();
    _adoptAbout(widget.about);
    _levelSub = ref.read(recorderServiceProvider).levels.listen((v) {
      if (!mounted) return;
      setState(() {
        _levels.add(v);
        if (_levels.length > kLevelBars) _levels.removeAt(0);
      });
    });
    _stateSub = ref.read(recorderServiceProvider).watch().listen(_onState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerDraftResume());
  }

  @override
  void dispose() {
    unawaited(_levelSub?.cancel());
    unawaited(_stateSub?.cancel());
    super.dispose();
  }

  /// Says why recording failed, once per error (storage full, capture
  /// stopped); never silent.
  void _onState(RecorderState state) {
    final error = state.error;
    if (error == null) {
      _shownError = null;
      return;
    }
    if (error == _shownError || !mounted) return;
    _shownError = error;
    final s = context.l10n;
    final message = switch (error) {
      SegmentedRecorderService.storageFullError => s.errorStorageFull,
      RecorderService.continueMissingError => null,
      _ => s.errorRecordingStopped,
    };
    if (message != null) showAppMessage(context, message);
  }

  Future<void> _offerDraftResume() async {
    if (_checkedDrafts) return;
    _checkedDrafts = true;
    // Never while a take is live (a continued draft lands here recording).
    final status = ref.read(recorderServiceProvider).state.status;
    if (status != RecorderStatus.idle) return;
    final drafts = await interruptedDrafts(ref);
    if (drafts.isEmpty || !mounted) return;
    unawaited(context.push('/record/continue'));
  }

  /// True from the first tap until start has settled: a double tap must
  /// not ask for permission twice or open a second recording.
  bool _toggling = false;

  Future<void> _toggle() async {
    if (_toggling) return;
    _toggling = true; // before the first await
    try {
      await _toggleOnce();
    } finally {
      _toggling = false;
    }
  }

  Future<void> _toggleOnce() async {
    final recorder = ref.read(recorderServiceProvider);
    final state = recorder.state;
    if (!state.canStop) {
      // Idle, failed, or the last take is finished (it waits as a draft).
      if (!await ensureTermsAccepted(context, ref) || !mounted) return;
      final ok = await recorder.ensurePermission();
      if (!ok) {
        if (mounted) await showMicPermissionDenied(context);
        return;
      }
      final id = _currentDraftId =
          'draft-${DateTime.now().millisecondsSinceEpoch}';
      setState(_levels.clear);
      final memory = await _memoryForTake();
      _takeAbout = memory.about;
      await recorder.start(
        draftId: id,
        narratorPersonId: memory.narrator,
        topic: _topic,
        promptId: _openedPrompt?.id,
        aboutPersonId: memory.about,
      );
    } else if (state.canPause) {
      await recorder.pause();
    } else if (state.canResume) {
      await recorder.resume();
    }
  }

  /// Who speaks in a new take and whom it remembers. A memory: me (or
  /// nobody when not linked), never the last narrator. Otherwise the last
  /// narrator.
  Future<({String? narrator, String? about})> _memoryForTake() async {
    final last = ref.read(settingsControllerProvider).lastNarratorId;
    if (_about == null || !await ref.read(remembranceEnabledProvider.future)) {
      return (narrator: last, about: null);
    }
    try {
      final space = await ref.read(currentSpaceProvider.future);
      if (space == null) return (narrator: last, about: null);
      final persons = await ref.read(personsProvider(space.id).future);
      final person = _remembered(_about, persons);
      if (person == null) return (narrator: last, about: null);
      final members = await ref.read(membersProvider(space.id).future);
      return (
        narrator: _memoryNarrator ?? _myPersonId(members),
        about: person.id,
      );
    } on Object catch (e, st) {
      // Recording must start even when the family can't be read.
      unawaited(Monitoring.captureException(e, st));
      return (narrator: null, about: _about);
    }
  }

  bool _uploading = false;

  /// "Upload a recording": pick a file on the phone, import it as a draft
  /// with the chosen narrator and topic, then open the save screen.
  Future<void> _upload() async {
    if (!await ensureTermsAccepted(context, ref) || !mounted) return;
    setState(() => _uploading = true);
    final memory = await _memoryForTake();
    if (!mounted) return;
    final draft = await pickAndImportRecording(
      context,
      ref,
      narratorPersonId: memory.narrator,
      topic: _topic,
      aboutPersonId: memory.about,
    );
    if (!mounted) return;
    setState(() => _uploading = false);
    if (draft != null) {
      await _finishTake(draft.id);
    }
  }

  Future<void> _done() async {
    final recorder = ref.read(recorderServiceProvider);
    await recorder.stop();
    final id = _currentDraftId ?? recorder.state.draftId;
    if (id != null && mounted) await _finishTake(id);
  }

  /// The take is finished: the send sheet (flag `fast_send`), else the save
  /// screen.
  Future<void> _finishTake(String draftId) async {
    // The draft carries the memory from here.
    final draft = await ref.read(draftStoreProvider).get(draftId);
    if (!mounted) return;
    if (draft?.aboutPersonId != null && draft?.aboutPersonId == _about) {
      _clearMemory();
    }
    if (!ref.read(fastSendProvider)) {
      unawaited(context.push(AppRoutes.recordNewStory(draftId)));
      return;
    }
    final recorder = ref.read(recorderServiceProvider);
    final sent = await showSendStorySheet(context, draftId);
    if (sent) await recorder.release(draftId);
    if (!mounted) return;
    // Closed any other way: the full form, so the take is never stranded.
    if (sent) {
      context.go(AppRoutes.stories);
    } else {
      unawaited(context.push(AppRoutes.recordNewStory(draftId)));
    }
  }

  Future<void> _close() async {
    final recorder = ref.read(recorderServiceProvider);
    // The draft is kept; a running take is paused, never lost.
    if (recorder.state.canPause) await recorder.pause();
    if (!mounted) return;
    _clearMemory();
    if (mounted) context.go(AppRoutes.stories);
  }

  Future<void> _pickNarrator(List<Person> persons, String spaceId) async {
    final s = context.l10n;
    final picked = await showAppSheet<String>(
      context,
      builder: (sheet) => _NarratorSheet(
        persons: persons,
        selectedId: _about == null
            ? ref.read(settingsControllerProvider).lastNarratorId
            : _memoryNarrator ??
                  _myPersonId(
                    ref.read(membersProvider(spaceId)).value ?? const [],
                  ),
        title: s.recordPickNarrator,
      ),
    );
    if (picked == null || !mounted) return;
    var id = picked;
    if (picked == _addPersonResult) {
      final created = await _addPerson(spaceId);
      if (created == null) return;
      id = created.id;
    }
    if (_about != null) setState(() => _memoryNarrator = id);
    ref.read(settingsControllerProvider.notifier).setLastNarrator(id);
    unawaited(Analytics.capture('recording_narrator_changed'));
  }

  Future<Person?> _addPerson(String spaceId) async {
    if (!await ensureTermsAccepted(context, ref) || !mounted) return null;
    final s = context.l10n;
    final controller = TextEditingController();
    final ok = await showAppSheet<bool>(
      context,
      builder: (sheet) => Padding(
        padding: EdgeInsets.all(AppDimens.lg).copyWith(
          bottom: MediaQuery.viewInsetsOf(sheet).bottom + AppDimens.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.recordAddPerson, style: AppTextStyles.headline),
            SizedBox(height: AppDimens.lg),
            AppTextField(
              controller: controller,
              label: s.recordPersonName,
              maxLength: 120,
            ),
            SizedBox(height: AppDimens.lg),
            AppButton.primary(
              label: s.done,
              onPressed: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    );
    final name = controller.text.trim();
    controller.dispose();
    if (ok != true || name.isEmpty || !mounted) return null;
    final result = await ref
        .read(familyRepositoryProvider)
        .createPerson(
          Person(id: '', spaceId: spaceId, fullName: name, createdBy: ''),
        );
    if (!mounted) return null;
    switch (result) {
      case Success(:final value):
        ref.invalidate(personsProvider(spaceId));
        return value;
      case Failed(:final failure):
        showAppMessage(context, failure.message(context.l10n));
        return null;
    }
  }

  Future<void> _pickTopic() async {
    final s = context.l10n;
    final picked = await showAppSheet<String>(
      context,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.all(AppDimens.lg),
          children: [
            _SheetRow(
              label: s.noTopic,
              selected: _topic == null,
              onTap: () => Navigator.pop(sheet, ''),
            ),
            for (final t in kStoryTopics)
              _SheetRow(
                label: topicLabel(s, t),
                selected: _topic == t,
                onTap: () => Navigator.pop(sheet, t),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _picked = picked.isEmpty ? null : picked;
      _pickedByUser = true;
    });
  }

  String? _note(AppLocalizations s, RecorderState state) =>
      switch (state.pauseReason) {
        PauseReason.interruption => s.recordPausedInterrupted,
        PauseReason.storage => s.recordPausedStorage,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final recorder = ref.watch(recorderServiceProvider);
    final settings = ref.watch(settingsControllerProvider);
    final space = ref.watch(currentSpaceProvider).value;
    final persons = space == null
        ? const <Person>[]
        : ref.watch(personsProvider(space.id)).value ?? const <Person>[];
    // Watched so the memory appears as soon as the flag answers.
    ref.watch(remembranceEnabledProvider);
    final memory = _remembered(_about, persons);
    final members = memory == null || space == null
        ? const <FamilyMember>[]
        : ref.watch(membersProvider(space.id)).value ?? const <FamilyMember>[];
    final narratorId = memory == null
        ? settings.lastNarratorId
        : _memoryNarrator ?? _myPersonId(members);
    final narrator = persons.where((p) => p.id == narratorId).firstOrNull;
    final prompts = starterQuestions(s);
    final flagOn = ref.watch(interviewPromptsEnabledProvider).value ?? false;
    if (flagOn) ref.watch(promptLibraryProvider);
    final chosen = _openedPrompt;
    final lang = Localizations.localeOf(context).languageCode;
    return StreamBuilder<RecorderState>(
      stream: recorder.watch(),
      initialData: recorder.state,
      builder: (context, snap) {
        final state = snap.data!;
        final live =
            state.status == RecorderStatus.recording ||
            state.status == RecorderStatus.paused;
        // A running take shows what it was started with.
        final shownMemory = live ? _remembered(_takeAbout, persons) : memory;
        return RecordView(
          memoryName: shownMemory?.fullName,
          onRemoveMemory: live ? null : _clearMemory,
          buttonState: switch (state.status) {
            RecorderStatus.recording => RecordButtonState.recording,
            RecorderStatus.paused => RecordButtonState.paused,
            _ => RecordButtonState.idle,
          },
          elapsed: state.elapsed,
          levels: List.of(_levels),
          narratorName: narrator?.fullName,
          narratorIsWoman: narrator?.gender == PersonGender.female,
          draftSaved: state.draftId != null,
          canFinish: state.canStop || state.hasTake,
          topicLabel: _topic == null ? null : topicShortLabel(s, _topic!),
          topicFullLabel: _topic == null ? null : topicLabel(s, _topic!),
          // A memory has its own subject; the starter question would only
          // push the record button off the screen.
          promptText: settings.showPrompts && shownMemory == null
              ? (chosen?.text(lang).question ??
                    prompts[_promptIndex % prompts.length])
              : null,
          promptFollowUp: settings.showPrompts && chosen != null
              ? (chosen.text(lang).followUps.isEmpty
                    ? null
                    : chosen.text(lang).followUps.join(' '))
              : null,
          onDifferentQuestion: () => setState(() => _promptIndex++),
          onMoreQuestions: flagOn
              ? () => unawaited(context.push(AppRoutes.promptsFrom('record')))
              : null,
          note: _note(s, state),
          onClose: _close,
          onToggle: _toggle,
          onPickNarrator: () => space == null
              ? null
              : unawaited(_pickNarrator(persons, space.id)),
          onPickTopic: () => unawaited(_pickTopic()),
          onDone: _done,
          onUpload: () => unawaited(_upload()),
          uploading: _uploading,
        );
      },
    );
  }
}

/// The starter questions, in the current language. Authored copy: it
/// comes from the ARB files, never from a hard-coded string.
List<String> starterQuestions(AppLocalizations s) => [
  s.recordPrompt1,
  s.recordPrompt2,
  s.recordPrompt3,
  s.recordPrompt4,
];

const _addPersonResult = '__add_person__';

class _NarratorSheet extends StatelessWidget {
  const _NarratorSheet({
    required this.persons,
    required this.selectedId,
    required this.title,
  });

  final List<Person> persons;
  final String? selectedId;
  final String title;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.all(AppDimens.lg),
        children: [
          Text(title, style: AppTextStyles.headline),
          SizedBox(height: AppDimens.sm),
          for (final p in persons)
            _SheetRow(
              label: p.fullName,
              selected: p.id == selectedId,
              onTap: () => Navigator.pop(context, p.id),
            ),
          _SheetRow(
            label: s.recordAddPerson,
            selected: false,
            onTap: () => Navigator.pop(context, _addPersonResult),
          ),
        ],
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppPressable(
    onTap: onTap,
    child: AppListRow(
      leading: SizedBox.square(
        dimension: AppDimens.iconMd,
        child: selected ? Icon(AdaptiveIcons.check(context)) : null,
      ),
      title: label,
    ),
  );
}
