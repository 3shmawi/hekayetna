@TestOn('!windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// check_ios_build.sh against a fake `app-store-connect` on PATH: no network,
/// no keys.
void main() {
  late Directory bin;

  setUp(() {
    bin = Directory.systemTemp.createTempSync('ios_build_');
    File('${bin.path}/app-store-connect').writeAsStringSync(r'''
#!/usr/bin/env bash
echo "$*" >> "$FAKE_LOG"
case "$1" in
  apps) echo '[{"id":"9","attributes":{"bundleId":"com.example.app.stg"}},{"id":"7","attributes":{"bundleId":"com.example.app"}}]' ;;
  builds)
    n=$(grep -c '^builds' "$FAKE_LOG")
    state=$(echo "$FAKE_STATES" | cut -d' ' -f"$n")
    case $state in
      ERROR) exit 1 ;;
      NONE|'') echo '[]' ;;
      *) echo "[{\"id\":\"b\",\"attributes\":{\"processingState\":\"$state\"}}]" ;;
    esac ;;
esac
''');
    Process.runSync('chmod', ['+x', '${bin.path}/app-store-connect']);
  });
  tearDown(() => bin.deleteSync(recursive: true));

  Future<({int code, String out, String log})> run(
    String states, {
    String minutes = '1',
  }) async {
    final log = File('${bin.path}/log')..writeAsStringSync('');
    final r = await Process.run(
      'bash',
      ['scripts/check_ios_build.sh'],
      environment: {
        'PATH': '${bin.path}:${Platform.environment['PATH']}',
        'BUNDLE_ID': 'com.example.app',
        'VERSION': '1.2.3',
        'BUILD': '40',
        'WAIT_MINUTES': minutes,
        'POLL_SECONDS': '0',
        'FAKE_LOG': log.path,
        'FAKE_STATES': states,
      },
    );
    return (code: r.exitCode, out: '${r.stdout}', log: log.readAsStringSync());
  }

  test('waits through errors and processing until Apple accepts', () async {
    final r = await run('ERROR NONE PROCESSING VALID');
    expect(r.code, 0, reason: r.out);
    expect(
      r.log,
      contains(
        '--app-id 7 --pre-release-version 1.2.3 --build-version-number 40',
      ),
    );
  });

  test('fails when Apple rejects the build', () async {
    for (final state in ['INVALID', 'FAILED']) {
      final r = await run('PROCESSING $state');
      expect(r.code, 1);
      expect(r.out, contains('Apple rejected 1.2.3 (40)'));
    }
  });

  test('fails when the build never appears', () async {
    final r = await run('NONE', minutes: '0');
    expect(r.code, 1);
    expect(r.out, contains("hasn't accepted 1.2.3 (40)"));
  });
}
