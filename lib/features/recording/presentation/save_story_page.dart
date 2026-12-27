import 'dart:async';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/auth_chrome.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/photos/data/models.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segment_joiner.dart';
import 'package:family_stories/features/recording/presentation/upload_recording.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart' as m;
import 'package:family_stories/features/stories/data/story_saver.dart';
import 'package:family_stories/features/stories/domain/story_form_validation.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/domain/visibility_sentence.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart'
    show contentDirection;
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

/// State of the early upload shown under the take card.
enum _EarlyUpload { idle, running, ready }

/// "Save the story": listen back, describe the story, choose who can listen
/// and save. The recording stays on the phone until the story exists.
class SaveStoryPage extends ConsumerStatefulWidget {
  const SaveStoryPage({required this.draftId, super.key});

  final String draftId;

  @override
  ConsumerState<SaveStoryPage> createState() => _SaveStoryPageState();
}

class _SaveStoryPageState extends ConsumerState<SaveStoryPage> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _dateLabel = TextEditingController();
  final _year = TextEditingController();
  m.StoryDraft? _draft;
  bool _missing = false;
  String? _topic;
  m.StoryVisibility _visibility =
      m.StoryVisibility.private; // always the default
  final _narrators = <String>{};
  final _people = <String>{};
  final _recipients = <String>{};
  final _photos = <String>{};
  bool _submitted = false;
  bool _busy = false;
  SavePhase? _phase;
  SavePhase? _failedPhase;
  AppFailure? _failure;

  /// The early upload (StorySaver.prepare): quiet status under the take card.
  _EarlyUpload _early = _EarlyUpload.idle;
  bool _prepareStarted = false;

  AudioPlayer? _player;

  /// The preview copy made for playback; removed with the page.
  String? _previewPath;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _dateLabel, _year]) {
      c.dispose();
    }
    final p = _player;
    if (p != null) unawaited(p.dispose());
    final preview = _previewPath;
    if (preview != null) {
      try {
        File(preview).deleteSync();
      } on Object catch (_) {
        // Already gone, or the disk refuses: it is only a temporary copy.
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    final draft = await ref.read(draftStoreProvider).get(widget.draftId);
    if (!mounted) return;
    if (draft == null) {
      setState(() => _missing = true);
      return;
    }
    final about = draft.aboutPersonId;
    // A memory of someone assumes no narrator: the last one may be them.
    final narrator =
        draft.narratorPersonId ??
        (about == null
            ? ref.read(settingsControllerProvider).lastNarratorId
            : null);
    setState(() {
      _draft = draft;
      _topic = draft.topic;
      if (narrator != null) _narrators.add(narrator);
      if (about != null) _people.add(about);
    });
    _maybePrepare();
  }

  /// Starts the upload while the user fills in the form, once, when the
  /// draft is loaded and the device is known to be online. A failure shows
  /// nothing: Save runs the upload again with its usual messages.
  void _maybePrepare() {
    final draft = _draft;
    if (draft == null || _prepareStarted || !mounted) return;
    // The send queue uploads by itself (spec 13).
    if (ref.read(fastSendProvider)) return;
    if (ref.read(onlineProvider).value != true) return;
    _prepareStarted = true;
    unawaited(_prepare(draft));
  }

  Future<void> _prepare(m.StoryDraft draft) async {
    setState(() => _early = _EarlyUpload.running);
    final watch = Stopwatch()..start();
    Result<PreparedUpload> result;
    try {
      result = await ref.read(storySaverProvider).prepare(draft);
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
      result = Failed(AppFailure.from(e));
    }
    // The take changed or the page is gone: this result is no longer ours.
    if (!mounted || _draft?.id != draft.id) return;
    switch (result) {
      case Success(:final value):
        unawaited(
          Analytics.capture('story_upload_prepared', {
            'bytes_bucket': _bytesBucket(value.bytes),
            'ms_bucket': _msBucket(watch.elapsedMilliseconds),
          }),
        );
        setState(() => _early = _EarlyUpload.ready);
      case Failed():
        setState(() => _early = _EarlyUpload.idle);
    }
  }

  static String _bytesBucket(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb < 1) return '<1MB';
    if (mb < 5) return '1-5MB';
    if (mb < 20) return '5-20MB';
    return '20MB+';
  }

  static String _msBucket(int ms) {
    if (ms < 2000) return '<2s';
    if (ms < 10000) return '2-10s';
    if (ms < 30000) return '10-30s';
    return '30s+';
  }

  StoryFormInput get _input => StoryFormInput(
    title: _title.text,
    description: _description.text,
    dateLabel: _dateLabel.text,
    yearText: _year.text,
    visibility: _visibility,
    recipientCount: _recipients.length,
  );

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || _busy) return;
    setState(() {
      _submitted = true;
      _failure = null;
    });
    if (validateStoryForm(_input).isNotEmpty) return;
    if (!await ensureTermsAccepted(context, ref) || !mounted || _busy) return;
    if (ref.read(fastSendProvider)) return await _send(draft);
    setState(() {
      _busy = true;
      _phase = SavePhase.preparing;
    });
    final recorder = ref.read(recorderServiceProvider);
    Result<m.Story> result;
    try {
      await _player?.pause();
      final saver = ref.read(storySaverProvider);
      result = await saver.save(
        draft,
        StorySaveRequest(
          title: _title.text,
          description: _description.text,
          dateLabel: _dateLabel.text,
          year: _input.year,
          topic: _topic,
          visibility: _visibility,
          narratorIds: _narrators.toList(),
          peopleIds: _people.toList(),
          recipientUserIds: _recipients.toList(),
          photoIds: _photos.toList(),
          waveform: recorder.waveform,
        ),
        onPhase: (p) {
          if (mounted) setState(() => _phase = p);
        },
      );
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
      result = Failed(AppFailure.from(e));
    }
    if (result is Success<m.Story>) await recorder.release(draft.id);
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        if (draft.aboutPersonId != null) {
          unawaited(Analytics.capture('memory_recorded'));
        }
        unawaited(
          Analytics.capture('story_saved', {
            'visibility': _visibility.name,
            'narrators_count': _narrators.length,
            'has_photos': _photos.isNotEmpty,
            'minutes_bucket': _minutesBucket(draft.durationSeconds),
          }),
        );
        ref.invalidate(storyFeedProvider);
        ref.read(reminderPromptProvider.notifier).storySent();
        showAppMessage(context, context.l10n.saveStorySaved);
        context.go(AppRoutes.storyDetail(value.id));
      case Failed(:final failure):
        unawaited(
          Analytics.capture('story_save_failed', {
            'failure_kind': failure.runtimeType.toString(),
          }),
        );
        setState(() {
          _busy = false;
          _failedPhase = _phase;
          _phase = null;
          _failure = failure;
        });
    }
  }

  /// With `fast_send` the queue takes the story from here (spec 13).
  Future<void> _send(m.StoryDraft draft) async {
    final recorder = ref.read(recorderServiceProvider);
    setState(() => _busy = true);
    try {
      await _player?.stop();
      final space = await ref.read(currentSpaceProvider.future);
      if (space == null) throw const NotFoundFailure();
      unawaited(
        Analytics.capture('story_send_tapped', {
          'has_title': true,
          'visibility': _visibility.name,
        }),
      );
      await ref
          .read(transferQueueProvider)!
          .send(
            draft,
            m.Story(
              id: '',
              spaceId: space.id,
              title: _title.text.trim(),
              description: _nullIfBlank(_description.text),
              topic: _topic,
              approxDateLabel: _nullIfBlank(_dateLabel.text),
              approxYear: _input.year,
              visibility: _visibility,
              audioPath: '',
              durationSeconds: draft.durationSeconds,
              createdBy: '',
              createdAt: draft.createdAt,
              narratorIds: _narrators.toList(),
              peopleIds: _people.toList(),
              photoIds: _photos.toList(),
              recipientUserIds: _recipients.toList(),
            ),
          );
      await recorder.release(draft.id);
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = AppFailure.from(e);
        });
      }
      return;
    }
    if (draft.aboutPersonId != null) {
      unawaited(Analytics.capture('memory_recorded'));
    }
    if (!mounted) return;
    ref
      ..invalidate(storyFeedProvider)
      ..read(reminderPromptProvider.notifier).storySent();
    context.go(AppRoutes.stories);
  }

  static String? _nullIfBlank(String text) =>
      text.trim().isEmpty ? null : text.trim();

  void _waitForSave() {
    if (mounted) showAppMessage(context, context.l10n.saveStoryWaitForSave);
  }

  static String _minutesBucket(int seconds) {
    final minutes = seconds / 60;
    if (minutes < 1) return '<1';
    if (minutes < 5) return '1-5';
    if (minutes < 15) return '5-15';
    return '15+';
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final s = context.l10n;
    return await showAdaptiveDialog<bool>(
          context: context,
          builder: (context) => AlertDialog.adaptive(
            title: Text(title),
            content: Text(body),
            actions: [
              AdaptiveDialogAction(
                isDefault: true,
                onPressed: () => Navigator.pop(context, false),
                child: Text(s.cancel),
              ),
              AdaptiveDialogAction(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _discardTake({required bool recordAgain}) async {
    final s = context.l10n;
    final draft = _draft;
    if (draft == null) return;
    final ok = recordAgain
        ? await _confirm(
            s.saveStoryRecordAgainTitle,
            s.saveStoryRecordAgainBody,
            s.saveStoryRecordAgain,
          )
        : await _confirm(
            s.saveStoryDeleteTitle,
            s.saveStoryDeleteBody,
            s.saveStoryDelete,
          );
    if (!ok || !mounted) return;
    await _player?.stop();
    // The take is going away, and its early upload with it (unless a story
    // uses it).
    unawaited(ref.read(storySaverProvider).discardPrepared(draft.id));
    await ref.read(recorderServiceProvider).discard();
    await ref.read(draftStoreProvider).delete(draft.id);
    unawaited(Analytics.capture('recording_take_discarded'));
    if (!mounted) return;
    context.go(recordAgain ? AppRoutes.record : AppRoutes.stories);
  }

  /// For an uploaded take: pick a different file, then replace this draft
  /// with it (the form keeps what was typed only for recorded takes; a new
  /// file opens a fresh save screen).
  Future<void> _chooseAnotherFile() async {
    final old = _draft;
    if (old == null) return;
    await _player?.stop();
    if (!mounted) return;
    if (!await ensureTermsAccepted(context, ref) || !mounted) return;
    final next = await pickAndImportRecording(
      context,
      ref,
      narratorPersonId: old.narratorPersonId,
      topic: old.topic,
      aboutPersonId: old.aboutPersonId,
    );
    if (next == null || !mounted) return;
    unawaited(ref.read(storySaverProvider).discardPrepared(old.id));
    await ref.read(draftStoreProvider).delete(old.id);
    if (!mounted) return;
    context.pushReplacement(AppRoutes.recordNewStory(next.id));
  }

  Future<void> _togglePlay() async {
    final draft = _draft;
    if (draft == null) return;
    var player = _player;
    if (player == null) {
      player = _player = AudioPlayer();
      try {
        final first = draft.segments.isEmpty ? '' : draft.segments.first.path;
        final multi = draft.segments.length > 1 || first.endsWith('.wav');
        var path = first;
        if (multi) {
          path = '${File(first).parent.path}/preview.wav';
          _previewPath = path;
          await SegmentJoiner.join(draft.segments, path);
        }
        await player.setFilePath(path);
      } on Exception catch (_) {
        _player = null;
        await player.dispose();
        if (mounted) {
          showAppMessage(context, context.l10n.saveStoryMissing);
        }
        return;
      }
    }
    if (player.playing) {
      await player.pause();
    } else {
      final dur = player.duration;
      if (dur != null && player.position >= dur) {
        await player.seek(Duration.zero);
      }
      unawaited(player.play());
    }
    if (mounted) setState(() {});
  }

  /// The failure line under the form. A timeout and a conflict stand alone
  /// (a conflict happens before any upload, so a step prefix would
  /// contradict it); other failures name the step that failed.
  String _failureText(AppLocalizations s) {
    final failure = _failure!;
    if (failure is TimeoutFailure) return s.saveStoryStillSending;
    if (failure is ConflictFailure) return failure.message(s);
    final step = switch (_failedPhase) {
      SavePhase.preparing => '${s.saveStoryFailedPrepare} ',
      SavePhase.uploading => '${s.saveStoryFailedUpload} ',
      SavePhase.creating => '${s.saveStoryFailedCreate} ',
      null => '',
    };
    return '$step${s.saveStoryFailed} ${failure.message(s)}';
  }

  String? _errorText(StoryFormError e, AppLocalizations s) => switch (e) {
    StoryFormError.titleEmpty => s.saveStoryErrTitleEmpty,
    StoryFormError.titleTooLong => s.saveStoryErrTitleTooLong,
    StoryFormError.descriptionTooLong => s.saveStoryErrDescriptionTooLong,
    StoryFormError.dateLabelTooLong => s.saveStoryErrDateTooLong,
    StoryFormError.yearInvalid => s.saveStoryErrYear,
    StoryFormError.noRecipients => s.saveStoryErrNoRecipients,
  };

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final online = ref.watch(onlineProvider).value ?? true;
    final fastSend = ref.watch(fastSendProvider);
    ref.listen(onlineProvider, (_, next) {
      if (next.value ?? false) _maybePrepare();
    });
    final space = ref.watch(currentSpaceProvider).value;
    final persons = space == null
        ? const <Person>[]
        : ref.watch(personsProvider(space.id)).value ?? const <Person>[];
    final members = space == null
        ? const <FamilyMember>[]
        : ref.watch(membersProvider(space.id)).value ?? const <FamilyMember>[];
    final photos = space == null
        ? const <Photo>[]
        : ref.watch(spacePhotosProvider(space.id)).value ?? const <Photo>[];
    final errors = _submitted
        ? validateStoryForm(_input).toSet()
        : const <StoryFormError>{};
    String? err(Set<StoryFormError> which) {
      final e = errors.where(which.contains).firstOrNull;
      return e == null ? null : _errorText(e, s);
    }

    final selectedNames = [
      for (final mem in members)
        if (_recipients.contains(mem.userId)) mem.displayName,
    ];
    final hk = context.hk;

    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _waitForSave();
      },
      child: AppScaffold(
        liftBottomOverKeyboard: true,
        title: s.saveStoryTitle,
        leading: AppIconButton(
          icon: AdaptiveIcons.back(context),
          tooltip: s.saveStoryBack,
          onPressed: _busy
              ? _waitForSave
              : () => context.canPop()
                    ? context.pop()
                    : context.go(AppRoutes.record),
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!online && !fastSend)
              Padding(
                padding: EdgeInsets.only(bottom: AppDimens.sm),
                child: Text(
                  s.saveStoryOffline,
                  style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
                ),
              ),
            if (_busy && _phase != null)
              Padding(
                padding: EdgeInsets.only(bottom: AppDimens.sm),
                child: Text(switch (_phase!) {
                  SavePhase.preparing => s.saveStoryPreparing,
                  SavePhase.uploading => s.saveStoryUploading,
                  SavePhase.creating => s.saveStoryCreating,
                }, style: AppTextStyles.caption.copyWith(color: hk.inkSoft)),
              ),
            if (_failure != null)
              Padding(
                padding: EdgeInsets.only(bottom: AppDimens.sm),
                child: Text(
                  _failureText(s),
                  style: AppTextStyles.caption.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            AppButton.primary(
              label: _failure != null ? s.retry : s.saveStoryButton,
              busy: _busy,
              onPressed: (online || fastSend) && _draft != null && !_busy
                  ? _save
                  : null,
            ),
          ],
        ),
        body: _missing
            ? Center(child: Text(s.saveStoryMissing))
            : _draft == null
            ? const LoadingView()
            : ListView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppDimens.lg,
                  AppDimens.sm,
                  AppDimens.lg,
                  AppDimens.xl,
                ),
                children: [
                  _TakeCard(
                    duration: Duration(seconds: _draft!.durationSeconds),
                    playing: _player?.playing ?? false,
                    onToggle: _togglePlay,
                    onRecordAgain: _busy
                        ? null
                        : _draft!.isUpload
                        ? _chooseAnotherFile
                        : () => _discardTake(recordAgain: true),
                    onDelete: _busy
                        ? null
                        : () => _discardTake(recordAgain: false),
                    fileName: _draft!.sourceFileName,
                  ),
                  if (!_busy && _early != _EarlyUpload.idle)
                    Padding(
                      padding: EdgeInsets.only(top: AppDimens.sm),
                      child: Text(
                        _early == _EarlyUpload.ready
                            ? s.saveStoryEarlyReady
                            : s.saveStoryEarlyPreparing,
                        key: const Key('save-early-status'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption.copyWith(
                          color: hk.inkSoft,
                        ),
                      ),
                    ),
                  SizedBox(height: AppDimens.lg),
                  AuthField(
                    label: s.storyTitle,
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    errorText: err({
                      StoryFormError.titleEmpty,
                      StoryFormError.titleTooLong,
                    }),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: AppDimens.md + AppDimens.xs / 2),
                  // Who tells it, the topic and how long it is.
                  Wrap(
                    spacing: AppDimens.sm,
                    runSpacing: AppDimens.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final p in persons)
                        if (_narrators.contains(p.id))
                          AppTag(
                            p.fullName,
                            textDirection: contentDirection(p.fullName),
                          ),
                      if (_topic != null) AppTag(topicLabel(s, _topic!)),
                      Text(
                        '· ${_clock(_draft!.durationSeconds)}',
                        textDirection: TextDirection.ltr,
                        style: AppTextStyles.caption.copyWith(
                          color: hk.inkSoft,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppDimens.lg),
                  Text(s.saveStoryWhoCanListen, style: AppTextStyles.headline),
                  SizedBox(height: AppDimens.md + AppDimens.xs / 2),
                  VisibilityPicker(
                    value: _toPicker(_visibility),
                    onChanged: (v) =>
                        setState(() => _visibility = _fromPicker(v)),
                    consequenceText: visibilitySentence(
                      s,
                      visibility: _visibility,
                      selectedNames: selectedNames,
                      familyCount: members.length,
                    ),
                    selectedPeople: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppDimens.sm,
                          runSpacing: AppDimens.sm,
                          children: [
                            for (final mem in members)
                              AppChip(
                                label: mem.displayName,
                                selected: _recipients.contains(mem.userId),
                                leading: PersonAvatar(
                                  name: mem.displayName,
                                  size: AppDimens.avatarChip,
                                ),
                                onTap: () => setState(
                                  () => _toggle(_recipients, mem.userId),
                                ),
                              ),
                          ],
                        ),
                        if (err({StoryFormError.noRecipients}) case final text?)
                          Padding(
                            padding: EdgeInsets.only(top: AppDimens.sm),
                            child: Text(
                              text,
                              style: AppTextStyles.caption.copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppDimens.xl),
                  AuthField(
                    label: s.description,
                    controller: _description,
                    maxLines: 3,
                    errorText: err({StoryFormError.descriptionTooLong}),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: AppDimens.md),
                  AuthField(
                    label: s.approxDate,
                    controller: _dateLabel,
                    errorText: err({StoryFormError.dateLabelTooLong}),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: AppDimens.md),
                  AuthField(
                    label: s.saveStoryYear,
                    controller: _year,
                    keyboardType: TextInputType.number,
                    errorText: err({StoryFormError.yearInvalid}),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: AppDimens.lg),
                  AppSectionLabel(s.topic),
                  _ChipWrap(
                    children: [
                      AppChip(
                        label: s.noTopic,
                        selected: _topic == null,
                        onTap: () => setState(() => _topic = null),
                      ),
                      for (final t in kStoryTopics)
                        AppChip(
                          label: topicLabel(s, t),
                          selected: _topic == t,
                          onTap: () => setState(() => _topic = t),
                        ),
                    ],
                  ),
                  if (persons.isNotEmpty) ...[
                    SizedBox(height: AppDimens.lg),
                    AppSectionLabel(s.narrators),
                    _ChipWrap(
                      children: [
                        for (final p in persons)
                          AppChip(
                            label: p.fullName,
                            selected: _narrators.contains(p.id),
                            onTap: () =>
                                setState(() => _toggle(_narrators, p.id)),
                          ),
                      ],
                    ),
                    SizedBox(height: AppDimens.lg),
                    AppSectionLabel(s.peopleMentioned),
                    _ChipWrap(
                      children: [
                        for (final p in persons)
                          AppChip(
                            label: p.fullName,
                            selected: _people.contains(p.id),
                            onTap: () => setState(() => _toggle(_people, p.id)),
                          ),
                      ],
                    ),
                  ],
                  // Linking a photo never widens the photo's own audience; only
                  // photos the member can already see are listed.
                  if (photos.isNotEmpty) ...[
                    SizedBox(height: AppDimens.lg),
                    AppSectionLabel(s.linkPhotos),
                    _ChipWrap(
                      children: [
                        for (final p in photos)
                          AppChip(
                            label:
                                p.caption ??
                                p.approxDateLabel ??
                                p.id.substring(0, 8),
                            selected: _photos.contains(p.id),
                            onTap: () => setState(() => _toggle(_photos, p.id)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  static String _clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  static void _toggle(Set<String> set, String id) =>
      set.contains(id) ? set.remove(id) : set.add(id);

  static StoryVisibility _toPicker(m.StoryVisibility v) => switch (v) {
    m.StoryVisibility.private => StoryVisibility.onlyMe,
    m.StoryVisibility.selected => StoryVisibility.selectedPeople,
    m.StoryVisibility.family => StoryVisibility.wholeFamily,
  };

  static m.StoryVisibility _fromPicker(StoryVisibility v) => switch (v) {
    StoryVisibility.onlyMe => m.StoryVisibility.private,
    StoryVisibility.selectedPeople => m.StoryVisibility.selected,
    StoryVisibility.wholeFamily => m.StoryVisibility.family,
  };
}

class _ChipWrap extends StatelessWidget {
  const _ChipWrap({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: AppDimens.sm),
    child: Wrap(
      spacing: AppDimens.sm,
      runSpacing: AppDimens.sm,
      children: children,
    ),
  );
}

/// The take at the top of the save screen (Design System card): listen
/// back, then record again (or choose another file for an uploaded take)
/// or delete it.
class _TakeCard extends StatelessWidget {
  const _TakeCard({
    required this.duration,
    required this.playing,
    required this.onToggle,
    required this.onRecordAgain,
    required this.onDelete,
    this.fileName,
  });

  final Duration duration;
  final bool playing;
  final VoidCallback onToggle;
  final VoidCallback? onRecordAgain;
  final VoidCallback? onDelete;

  /// Set when the take is an uploaded file: shown as the card's title, and
  /// "Record again" becomes "Choose another file".
  final String? fileName;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final mm = duration.inMinutes.toString();
    final ss = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final radius = BorderRadius.circular(AppDimens.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: AppTheme.cardShadow(scheme.brightness),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton.filled(
                  icon: PlayPauseIcon(playing: playing),
                  tooltip: playing ? s.saveStoryPauseListen : s.saveStoryPlay,
                  onPressed: onToggle,
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    minimumSize: Size.square(AppDimens.targetMin),
                  ),
                ),
                SizedBox(width: AppDimens.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName ?? s.saveStoryYourRecording,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        '$mm:$ss',
                        textDirection: TextDirection.ltr,
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                // Delete asks once before anything is removed.
                IconButton(
                  icon: Icon(AdaptiveIcons.delete(context)),
                  color: scheme.error,
                  tooltip: s.saveStoryDelete,
                  onPressed: onDelete,
                  constraints: BoxConstraints.tightFor(
                    width: AppDimens.targetMin,
                    height: AppDimens.targetMin,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.md),
            AppButton.secondary(
              label: fileName == null
                  ? s.saveStoryRecordAgain
                  : s.saveStoryChooseAnotherFile,
              onPressed: onRecordAgain,
            ),
          ],
        ),
      ),
    );
  }
}
