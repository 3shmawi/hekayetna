import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/ui/record_button.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segmented_recorder_service.dart';
import 'package:family_stories/features/recording/presentation/record_page.dart';
import 'package:family_stories/features/settings/data/settings_repository.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/pump_app.dart';

class _Recorder implements RecorderService {
  final _controller = StreamController<RecorderState>.broadcast();
  bool permission = true;
  var _state = const RecorderState(status: RecorderStatus.idle);

  void emit(RecorderState s) {
    _state = s;
    _controller.add(s);
  }

  @override
  RecorderState get state => _state;
  @override
  Stream<RecorderState> watch() => _controller.stream;
  @override
  Stream<double> get levels => const Stream.empty();
  @override
  List<int>? get waveform => null;
  @override
  Future<bool> ensurePermission() async => permission;
  @override
  Future<void> continueDraft(String draftId) async {}
  @override
  Future<void> start({
    required String draftId,
    String? narratorPersonId,
    String? topic,
    String? promptId,
    String? aboutPersonId,
  }) async => started.add(draftId);
  final started = <String>[];
  @override
  Future<void> pause({PauseReason reason = PauseReason.user}) async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> discard() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  late _Recorder recorder;

  Future<void> pumpRecord(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    recorder = _Recorder();
    await t.pumpApp(
      ProviderScope(
        overrides: [
          draftStoreProvider.overrideWithValue(MemoryDraftStore()),
          recorderServiceProvider.overrideWithValue(recorder),
          settingsRepositoryProvider.overrideWithValue(
            SettingsRepository(prefs),
          ),
        ],
        child: const RecordPage(),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('mic denied shows why, never a silent return', (t) async {
    await pumpRecord(t);
    recorder.permission = false;
    await t.tap(find.byType(RecordButton));
    await t.pumpAndSettle();
    expect(find.text(l10nEn.micPermissionTitle), findsOneWidget);
    expect(find.text(l10nEn.micPermissionBody), findsOneWidget);
    await t.expectAccessible();
  });

  testWidgets('Record works again after a finished take', (t) async {
    await pumpRecord(t);
    recorder.emit(
      const RecorderState(status: RecorderStatus.stopped, draftId: 'old'),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(RecordButton));
    await t.pumpAndSettle();
    expect(recorder.started, hasLength(1));
    expect(recorder.started.single, isNot('old'));
  });

  testWidgets('storage full is shown to the user', (t) async {
    await pumpRecord(t);
    recorder.emit(
      const RecorderState(
        status: RecorderStatus.failed,
        error: SegmentedRecorderService.storageFullError,
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text(l10nEn.errorStorageFull), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('a capture failure is shown to the user', (t) async {
    await pumpRecord(t);
    recorder.emit(
      const RecorderState(
        status: RecorderStatus.paused,
        draftId: 'd',
        error: RecorderService.recordingFailedError,
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text(l10nEn.errorRecordingStopped), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 10));
  });
}
