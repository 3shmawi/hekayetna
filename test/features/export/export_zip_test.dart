import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:family_stories/features/export/data/export_zip.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/export_fakes.dart';

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('zip_test'));
  tearDown(() => temp.deleteSync(recursive: true));

  test('files come back byte for byte, stored, with UTF-8 names', () async {
    final audio = sampleBytes(3 * 1024 * 1024 + 17);
    final source = File('${temp.path}/a.m4a')..writeAsBytesSync(audio);
    const name = 'audio/001 - أول أم علي 🌙 #1 100%.m4a';
    final path = '${temp.path}/out.zip';

    final zip = await IsolateZipSession.open(path);
    final added = await zip.addFile(source.path, name);
    final missing = await zip.addFile('${temp.path}/gone.m4a', 'audio/x.m4a');
    await zip.addText('README.txt', 'حكايات العيلة');
    await zip.close();
    final archive = ZipDecoder().decodeBytes(
      File(path).readAsBytesSync(),
      verify: true,
    );

    expect(added, isTrue);
    expect(missing, isFalse);
    expect([for (final f in archive) f.name], [name, 'README.txt']);
    expect(archive.first.compression, CompressionType.none);
    expect(archive.first.content, audio);
    expect(utf8.decode(archive.last.content), 'حكايات العيلة');
  });

  test('entries reach the disk as they are added, not at the end', () async {
    // 64 MB of zeros that take no disk space to make.
    final big = File('${temp.path}/big.wav');
    big.openSync(mode: FileMode.write)
      ..truncateSync(64 * 1024 * 1024)
      ..closeSync();
    final path = '${temp.path}/out.zip';

    final zip = await IsolateZipSession.open(path);
    await zip.addFile(big.path, 'audio/big.wav');
    final beforeClose = File(path).lengthSync();
    await zip.close();

    // All but the last buffer (1 MB) is already on disk.
    expect(beforeClose, greaterThan(62 * 1024 * 1024));
  });

  test('many entries keep their own bytes', () async {
    final path = '${temp.path}/out.zip';
    final zip = await IsolateZipSession.open(path);

    for (var i = 0; i < 300; i++) {
      final file = File('${temp.path}/$i')..writeAsBytesSync([i % 256, 7]);
      await zip.addFile(file.path, 'audio/$i.m4a');
    }
    await zip.close();
    final archive = ZipDecoder().decodeBytes(
      File(path).readAsBytesSync(),
      verify: true,
    );

    expect(archive.length, 300);
    expect(archive.files[299].content, [299 % 256, 7]);
  });

  test('abort stops and later calls fail', () async {
    final zip = await IsolateZipSession.open('${temp.path}/out.zip');

    await zip.abort();
    await zip.abort();

    await expectLater(zip.addText('a', 'b'), throwsA(isA<ZipFailure>()));
  });

  test('a target that cannot be written fails', () async {
    final opening = IsolateZipSession.open(temp.path);

    await expectLater(opening, throwsA(isA<ZipFailure>()));
  });
}
