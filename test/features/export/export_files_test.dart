import 'dart:io';

import 'package:family_stories/features/export/data/export_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late ExportFiles files;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('files_test');
    files = ExportFiles(temporary: () async => temp);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File make(String path, {Duration age = Duration.zero}) =>
      File('${temp.path}/$path')
        ..createSync(recursive: true)
        ..setLastModifiedSync(DateTime.now().subtract(age));

  test('at start: partials go, finished files stay for a day', () async {
    const day = Duration(hours: 25);
    final fresh = make('exports/fresh.zip');
    final old = make('exports/old.zip', age: day);
    final partial = make('exports/job-1/archive.zip.part');
    final shared = make('share_plus/old.zip', age: day);
    final other = make('share_plus/photo.jpg', age: day);

    await files.purgeStale();

    expect(fresh.existsSync(), isTrue);
    expect(old.existsSync(), isFalse);
    expect(partial.existsSync(), isFalse);
    expect(shared.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('wipe removes every export, only ours', () async {
    final zip = make('exports/a.zip');
    final shared = make('share_plus/a.zip');
    final other = make('other/a.zip');

    await files.wipe();
    await files.wipe();

    expect(zip.existsSync(), isFalse);
    expect(shared.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });
}
