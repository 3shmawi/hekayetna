import 'dart:async';
import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/recording/data/segment_joiner.dart';
import 'package:family_stories/features/recording/presentation/send_story_view.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/story_form_validation.dart';
import 'package:family_stories/features/stories/domain/visibility_sentence.dart';
import 'package:family_stories/features/stories/player/audio_engine.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Plays the take in the sheet, apart from the app's story player. Tests
/// override it.
final Provider<AudioEngine> previewEngineProvider =
    Provider.autoDispose<AudioEngine>((ref) {
      final engine = JustAudioEngine();
      ref.onDispose(engine.dispose);
      return engine;
    });

enum _SheetResult { sent, more }

/// Opens the send sheet for the take [draftId]. True when the story was
/// handed to the send queue.
Future<bool> showSendStorySheet(BuildContext context, String draftId) async {
  final result = await showAppSheet<_SheetResult>(
    context,
    // Over the floating tab bar, which would otherwise hide Send.
    handleInside: true,
    builder: (_) => SendStorySheet(draftId: draftId),
  );
  return result == _SheetResult.sent;
}

/// Wires the take, the family and the send queue into [SendStoryView].
class SendStorySheet extends ConsumerStatefulWidget {
  const SendStorySheet({required this.draftId, super.key});

  final String draftId;

  @override
  ConsumerState<SendStorySheet> createState() => _SendStorySheetState();
}

class _SendStorySheetState extends ConsumerState<SendStorySheet> {
  final _title = TextEditingController();
  StoryDraft? _draft;
  var _missing = false;

  /// Always starts private: sharing is never a habit that leaks (D2).
  StoryVisibility _visibility = StoryVisibility.private;
  final _recipients = <String>{};
  var _submitted = false;
  var _busy = false;
  var _playing = false;
  var _loaded = false;
  String? _previewPath;
  StreamSubscription<void>? _completed;
  late final AudioEngine _engine;

  @override
  void initState() {
    super.initState();
    _engine = ref.read(previewEngineProvider);
    _completed = _engine.completed.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_completed?.cancel());
    _title.dispose();
    final preview = _previewPath;
    if (preview != null) {
      try {
        File(preview).deleteSync();
      } on Object catch (_) {
        // Already gone: it is only a temporary copy.
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    final draft = await ref.read(draftStoreProvider).get(widget.draftId);
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _missing = draft == null;
    });
  }

  Future<void> _togglePlay() async {
    final draft = _draft;
    if (draft == null) return;
    if (_playing) {
      await _engine.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      if (!_loaded) {
        final first = draft.segments.isEmpty ? '' : draft.segments.first.path;
        var path = first;
        if (!draft.isUpload &&
            (draft.segments.length > 1 || first.endsWith('.wav'))) {
          path = '${File(first).parent.path}/preview.wav';
          _previewPath = path;
          await SegmentJoiner.join(draft.segments, path);
        }
        await _engine.load(path);
        _loaded = true;
      } else {
        final total = _engine.duration;
        if (total != null && _engine.position >= total) {
          await _engine.seek(Duration.zero);
        }
      }
      unawaited(_engine.play());
      if (mounted) setState(() => _playing = true);
    } on Exception catch (_) {
      if (mounted) showAppMessage(context, context.l10n.saveStoryMissing);
    }
  }

  /// The narrator the save screen would pick: the take's, else the last one.
  /// A memory of someone assumes none (the last one may be them).
  String? get _narratorId =>
      _draft?.narratorPersonId ??
      (_draft?.aboutPersonId == null
          ? ref.read(settingsControllerProvider).lastNarratorId
          : null);

  String _suggestion(List<Person> persons) {
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    final name =
        persons.where((p) => p.id == _narratorId).firstOrNull?.fullName ??
        s.feedNarratorFallback;
    final date = localizedDigits(
      DateFormat.MMMd(locale.toString()).format(_draft!.createdAt),
      locale,
    );
    return s.sendTitleSuggestion(name, date);
  }

  StoryFormInput _input(String title) => StoryFormInput(
    title: title,
    visibility: _visibility,
    recipientCount: _recipients.length,
  );

  Future<void> _send(String suggestion) async {
    final draft = _draft;
    if (draft == null || _busy) return;
    final typed = _title.text.trim();
    final title = typed.isEmpty ? suggestion : typed;
    setState(() => _submitted = true);
    if (validateStoryForm(_input(title)).isNotEmpty) return;
    if (!await ensureTermsAccepted(context, ref) || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await _engine.stop();
      final space = await ref.read(currentSpaceProvider.future);
      final queue = ref.read(transferQueueProvider);
      if (space == null || queue == null) throw const NotFoundFailure();
      unawaited(
        Analytics.capture('story_send_tapped', {
          'has_title': typed.isNotEmpty,
          'visibility': _visibility.name,
        }),
      );
      // Someone deleted since would make the server refuse the story.
      final persons = ref.read(personsProvider(space.id)).value;
      final narrator =
          persons == null || persons.any((p) => p.id == _narratorId)
          ? _narratorId
          : null;
      final about = draft.aboutPersonId;
      final aboutThere =
          about != null &&
          (persons == null || persons.any((p) => p.id == about));
      await queue.send(
        draft,
        Story(
          id: '',
          spaceId: space.id,
          title: title,
          topic: draft.topic,
          visibility: _visibility,
          audioPath: '',
          durationSeconds: draft.durationSeconds,
          createdBy: '',
          createdAt: draft.createdAt,
          narratorIds: [?narrator],
          peopleIds: [if (aboutThere) about],
          recipientUserIds: _recipients.toList(),
        ),
      );
      if (about != null) unawaited(Analytics.capture('memory_recorded'));
      ref
        ..invalidate(storyFeedProvider)
        ..read(reminderPromptProvider.notifier).storySent();
      if (mounted) Navigator.of(context).pop(_SheetResult.sent);
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
      if (!mounted) return;
      setState(() => _busy = false);
      showAppMessage(context, AppFailure.from(e).message(context.l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    ref.watch(previewEngineProvider);
    final space = ref.watch(currentSpaceProvider).value;
    final persons = space == null
        ? const <Person>[]
        : ref.watch(personsProvider(space.id)).value ?? const <Person>[];
    final members = space == null
        ? const <FamilyMember>[]
        : ref.watch(membersProvider(space.id)).value ?? const <FamilyMember>[];
    final draft = _draft;
    if (_missing) {
      return Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Text(s.saveStoryMissing, textAlign: TextAlign.center),
      );
    }
    if (draft == null) return const LoadingView();
    final suggestion = _suggestion(persons);
    final typed = _title.text.trim();
    final errors = _submitted
        ? validateStoryForm(_input(typed.isEmpty ? suggestion : typed)).toSet()
        : const <StoryFormError>{};
    return SendStoryView(
      duration: Duration(seconds: draft.durationSeconds),
      playing: _playing,
      onTogglePlay: () => unawaited(_togglePlay()),
      titleController: _title,
      titleSuggestion: suggestion,
      titleError: errors.contains(StoryFormError.titleTooLong)
          ? s.saveStoryErrTitleTooLong
          : null,
      visibility: _visibility,
      onVisibility: (v) => setState(() => _visibility = v),
      members: members,
      recipients: _recipients,
      onToggleRecipient: (id) => setState(
        () => _recipients.contains(id)
            ? _recipients.remove(id)
            : _recipients.add(id),
      ),
      recipientsError: errors.contains(StoryFormError.noRecipients)
          ? s.saveStoryErrNoRecipients
          : null,
      consequence: visibilitySentence(
        s,
        visibility: _visibility,
        selectedNames: [
          for (final m in members)
            if (_recipients.contains(m.userId)) m.displayName,
        ],
        familyCount: members.length,
      ),
      busy: _busy,
      onSend: _busy ? null : () => unawaited(_send(suggestion)),
      onMoreDetails: () => Navigator.of(context).pop(_SheetResult.more),
    );
  }
}
