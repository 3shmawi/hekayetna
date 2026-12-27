import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/elder/domain/elder_logic.dart';
import 'package:family_stories/features/elder/presentation/elder_providers.dart';
import 'package:family_stories/features/elder/presentation/elder_record_view.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/recording/presentation/mic_permission.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_saver.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

enum _Step { record, ask, saving, failed, thanks }

/// Elder recording (spec 08): the recorder of spec 04 with the narrator fixed
/// to the elder, then one question, then the spec 04 / spec 13 save.
class ElderRecordPage extends ConsumerStatefulWidget {
  const ElderRecordPage({super.key});

  /// How long the thanks stay before going home.
  static const thanksFor = Duration(seconds: 3);

  @override
  ConsumerState<ElderRecordPage> createState() => _ElderRecordPageState();
}

class _ElderRecordPageState extends ConsumerState<ElderRecordPage> {
  _Step _step = _Step.record;
  bool _busy = true; // until an older take is put away
  double _progress = 0;

  /// The finished take, once Done was tapped.
  late String _draftId;
  List<int>? _waveform;
  late bool _share;

  /// The question of the running or paused take.
  String? _promptId;
  Timer? _thanks;
  StreamSubscription<RecorderState>? _sub;
  late RecorderState _recorder;

  @override
  void initState() {
    super.initState();
    final service = ref.read(recorderServiceProvider);
    _recorder = service.state;
    _sub = service.watch().listen((s) {
      if (mounted) setState(() => _recorder = s);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  @override
  void dispose() {
    _thanks?.cancel();
    unawaited(_sub?.cancel());
    super.dispose();
  }

  /// Silences any story, and makes the recorder ready. A take of the elder's
  /// that is still paused is shown to be finished; anything else is closed
  /// and stays on the phone as a draft.
  Future<void> _prepare() async {
    if (!mounted) return;
    await ref.read(audioPlayerControllerProvider.notifier).stop();
    if (!mounted) return;
    final service = ref.read(recorderServiceProvider);
    final state = service.state;
    final id = state.draftId;
    var mine = false;
    if (id != null && state.canStop) {
      final draft = await ref.read(draftStoreProvider).get(id);
      mine =
          draft?.narratorPersonId ==
          ref.read(settingsControllerProvider).elderPersonId;
      if (mine) _promptId = draft?.promptId;
    }
    if (!mine && state.status != RecorderStatus.idle) {
      if (state.canStop) await service.stop();
      await service.discard(); // the draft's files stay
    }
    if (!mounted) return;
    setState(() {
      _recorder = service.state;
      _busy = false;
    });
  }

  Future<void> _toggle() async {
    if (_busy) return;
    _busy = true;
    try {
      final service = ref.read(recorderServiceProvider);
      final state = service.state;
      if (state.canPause) {
        await service.pause();
      } else if (state.canResume) {
        await service.resume();
      } else {
        if (!await ensureTermsAccepted(context, ref) || !mounted) return;
        if (!await service.ensurePermission()) {
          if (mounted) await showMicPermissionDenied(context);
          return;
        }
        _promptId = ref.read(elderQuestionProvider)?.id;
        await service.start(
          draftId: 'draft-${DateTime.now().millisecondsSinceEpoch}',
          narratorPersonId: ref.read(settingsControllerProvider).elderPersonId,
          topic: ref
              .read(promptLibraryProvider)
              .value
              ?.byId(_promptId ?? '')
              ?.topic,
          promptId: _promptId,
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _done() async {
    if (_busy) return;
    _busy = true;
    try {
      final service = ref.read(recorderServiceProvider);
      await service.stop();
      final id = service.state.draftId;
      if (id == null || !mounted) return;
      _waveform = service.waveform;
      // Ready for the next story; the draft stays on the phone.
      await service.discard();
      if (!mounted) return;
      setState(() {
        _draftId = id;
        _step = _Step.ask;
      });
    } finally {
      _busy = false;
    }
  }

  Future<void> _home() async {
    final service = ref.read(recorderServiceProvider);
    // A running take is paused, never lost.
    if (service.state.canPause) await service.pause();
    if (mounted) context.go(AppRoutes.elderHome);
  }

  Future<void> _save() async {
    if (_busy) return;
    // A take from before the rules: declining keeps it and the question.
    if (!await ensureTermsAccepted(context, ref) || !mounted || _busy) return;
    _busy = true;
    setState(() {
      _step = _Step.saving;
      _progress = 0.1;
    });
    final visibility = _share
        ? StoryVisibility.family
        : StoryVisibility.private;
    var saved = false;
    try {
      final draft = await ref.read(draftStoreProvider).get(_draftId);
      if (draft == null) throw const NotFoundFailure();
      final space = await ref.read(currentSpaceProvider.future);
      if (space == null) throw const NotFoundFailure();
      final elder = ref.read(settingsControllerProvider).elderPersonId;
      final narrators = [?elder];
      final title = await _title(draft);
      if (ref.read(fastSendProvider)) {
        await ref
            .read(transferQueueProvider)!
            .send(
              draft,
              Story(
                id: '',
                spaceId: space.id,
                title: title,
                topic: draft.topic,
                visibility: visibility,
                audioPath: '',
                durationSeconds: draft.durationSeconds,
                createdBy: '',
                createdAt: draft.createdAt,
                narratorIds: narrators,
              ),
            );
        saved = true;
      } else {
        final result = await ref
            .read(storySaverProvider)
            .save(
              draft,
              StorySaveRequest(
                title: title,
                topic: draft.topic,
                visibility: visibility,
                narratorIds: narrators,
                waveform: _waveform,
              ),
              onPhase: (phase) {
                if (!mounted) return;
                setState(
                  () => _progress = switch (phase) {
                    SavePhase.preparing => 0.2,
                    SavePhase.uploading => 0.6,
                    SavePhase.creating => 0.9,
                  },
                );
              },
            );
        saved = result is Success<Story>;
      }
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
    } finally {
      _busy = false;
    }
    if (!mounted) return;
    if (!saved) {
      setState(() => _step = _Step.failed);
      return;
    }
    unawaited(Analytics.capture('elder_story_recorded', {'shared': _share}));
    ref.invalidate(storyFeedProvider);
    setState(() => _step = _Step.thanks);
    _thanks = Timer(ElderRecordPage.thanksFor, () => unawaited(_home()));
  }

  /// The question asked when the take was recorded, else the date.
  Future<String> _title(StoryDraft draft) async {
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    String? question;
    final promptId = draft.promptId;
    if (promptId != null) {
      final library = await ref.read(promptLibraryProvider.future);
      question = library.byId(promptId)?.text(locale.languageCode).question;
    }
    final date = localizedDigits(
      DateFormat.yMMMd(locale.toString()).format(draft.createdAt),
      locale,
    );
    return elderTitle(question, s.elderStoryFrom(date));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final gender = ref.watch(elderPersonProvider)?.gender?.name ?? 'other';
    final suggested = ref.watch(elderQuestionProvider);
    final library = ref.watch(promptLibraryProvider).value;
    final live = _recorder.canStop;
    final prompt = live ? library?.byId(_promptId ?? '') : suggested;
    final lang = Localizations.localeOf(context).languageCode;
    return PopScope(
      // Never leave half-way through saving.
      canPop: _step != _Step.saving,
      onPopInvokedWithResult: (didPop, _) {
        final service = ref.read(recorderServiceProvider);
        if (didPop && service.state.canPause) unawaited(service.pause());
      },
      child: switch (_step) {
        _Step.record => ElderRecordView(
          gender: gender,
          buttonState: switch (_recorder.status) {
            RecorderStatus.recording => RecordButtonState.recording,
            RecorderStatus.paused => RecordButtonState.paused,
            _ => RecordButtonState.idle,
          },
          elapsed: live ? _recorder.elapsed : Duration.zero,
          question: prompt?.text(lang).question,
          note: switch (_recorder.error) {
            null => null,
            SegmentedRecorderService.storageFullError => s.errorStorageFull,
            _ => s.errorRecordingStopped,
          },
          onToggle: () => unawaited(_toggle()),
          onDone: live ? () => unawaited(_done()) : null,
          onBack: () => unawaited(_home()),
        ),
        _Step.ask => ElderShareView(
          gender: gender,
          onKeep: () {
            _share = false;
            unawaited(_save());
          },
          onShare: () {
            _share = true;
            unawaited(_save());
          },
        ),
        _Step.saving || _Step.failed => ElderSavingView(
          progress: _progress,
          failed: _step == _Step.failed,
          onRetry: () => unawaited(_save()),
          onHome: () => unawaited(_home()),
        ),
        _Step.thanks => ElderThanksView(onTap: () => unawaited(_home())),
      },
    );
  }
}
