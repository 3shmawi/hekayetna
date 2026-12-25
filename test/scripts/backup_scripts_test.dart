@TestOn('!windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// scripts/backup.sh and backup_retention.sh against local directories and
/// fake tools on PATH (no network, no keys): `supabase` writes a small dump,
/// `rclone` works on folders, `age` marks what it "encrypted". Also the
/// "nothing configured" paths of the backup workflow and symbol upload.
void main() {
  late Directory root;

  const fakeSupabase = r'''
#!/usr/bin/env bash
[ -z "${FAKE_DUMP_FAIL:-}" ] || { echo "connect to secret-host failed" >&2; exit 1; }
while [ $# -gt 0 ]; do [ "$1" = -f ] && file=$2; shift; done
{
  echo 'COPY "public"."stories" ("id", "title") FROM stdin;'
  i=0
  while [ "$i" -lt "${FAKE_STORIES:-2}" ]; do
    printf '%s\tGrandma Sara\n' "$i"; i=$((i + 1))
  done
  echo '\.'
  echo 'COPY "auth"."users" ("id") FROM stdin;'
  echo '1'
  echo '\.'
} >"$file"
''';

  const fakeRclone = r'''
#!/usr/bin/env bash
cmd=$1; shift
pst=false; args=()
while [ $# -gt 0 ]; do
  case $1 in
    -R|--files-only|--use-server-modtime) ;;
    --format) pst=true; shift ;;
    --separator) shift ;;
    *) args+=("$1") ;;
  esac
  shift
done
case $cmd in
  lsf)
    cd "${args[0]}" || exit 3
    find . -type f | sed 's#^\./##' | sort | while read -r f; do
      if $pst; then
        printf '%s\t%s\t2026-01-02 03:04:05\n' "$f" "$(wc -c <"$f" | tr -d ' ')"
      else
        echo "$f"
      fi
    done ;;
  copyto) mkdir -p "$(dirname "${args[1]}")"; cp "${args[0]}" "${args[1]}" ;;
  cat) cat "${args[0]}" ;;
  deletefile) rm "${args[0]}" ;;
  *) exit 2 ;;
esac
''';

  const fakeAge = r'''
#!/usr/bin/env bash
while [ $# -gt 0 ]; do
  case $1 in -r) shift ;; -o) out=$2; shift ;; *) in=$1 ;; esac
  shift
done
{ echo SEALED; cat "$in"; } >"$out"
''';

  setUp(() {
    root = Directory.systemTemp.createTempSync('backup_');
    for (final entry in {
      'supabase': fakeSupabase,
      'rclone': fakeRclone,
      'age': fakeAge,
    }.entries) {
      final file = File('${root.path}/bin/${entry.key}')
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);
      Process.runSync('chmod', ['+x', file.path]);
    }
    for (final dir in ['src/story-audio', 'src/family-photos', 'dst']) {
      Directory('${root.path}/$dir').createSync(recursive: true);
    }
  });

  tearDown(() => root.deleteSync(recursive: true));

  void put(String path, [String text = 'sound']) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  List<String> stored() =>
      Directory('${root.path}/dst')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.substring('${root.path}/dst/'.length))
          .toList()
        ..sort();

  Future<ProcessResult> backup(String run, [Map<String, String>? env]) =>
      Process.run(
        'bash',
        ['scripts/backup.sh'],
        environment: {
          'PATH': '${root.path}/bin:${Platform.environment['PATH']}',
          'BACKUP_DB_URL': 'postgresql://u@h/db',
          'BACKUP_AGE_RECIPIENT': 'age1test',
          'BACKUP_SRC': '${root.path}/src/',
          'BACKUP_DST': '${root.path}/dst',
          'BACKUP_RUN_ID': run,
          // The same here and in CI, which sets it to "true".
          'GITHUB_ACTIONS': '',
          ...?env,
        },
      );

  Future<void> ok(String run, [Map<String, String>? env]) async {
    final r = await backup(run, env);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
  }

  test('first run: everything encrypted, counted, nothing named', () async {
    put('src/story-audio/fam/u/sara.m4a');
    put('src/family-photos/fam/u/a b.jpg', 'picture');

    final r = await backup('2026-12-06T024100Z');

    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    expect(stored(), [
      'files/family-photos/fam/u/a b.jpg.7-20260102030405.age',
      'files/story-audio/fam/u/sara.m4a.5-20260102030405.age',
      'runs/2026-12-06T024100Z/db.tar.age',
      'runs/2026-12-06T024100Z/files.txt',
      'runs/2026-12-06T024100Z/manifest.json',
    ]);
    for (final file in stored().where((f) => f.endsWith('.age'))) {
      expect(
        File('${root.path}/dst/$file').readAsBytesSync().take(6),
        'SEALED'.codeUnits,
      );
    }
    final manifest = File(
      '${root.path}/dst/runs/2026-12-06T024100Z/manifest.json',
    ).readAsStringSync();
    expect(manifest, contains('"stories": 2'));
    expect(manifest, contains('"story_audio": 1'));
    // The log is public: counts only.
    final log = '${r.stdout}${r.stderr}';
    expect(log, contains('2 stories'));
    for (final secret in ['sara', 'fam/', 'Grandma', 'postgresql']) {
      expect(log, isNot(contains(secret)));
    }
  });

  test('the next run uploads only new files', () async {
    put('src/story-audio/fam/u/one.m4a');
    await ok('2026-12-06T024100Z');
    put('src/story-audio/fam/u/two.m4a');

    final r = await backup('2026-12-13T024100Z');

    expect(r.stdout, contains('1 new'));
    expect(r.stdout, contains('1 already there'));
  });

  test('a failed dump writes and deletes nothing, and says little', () async {
    put('src/story-audio/fam/u/one.m4a');
    await ok('2026-01-04T024100Z');
    final before = stored();

    final r = await backup('2026-12-13T024100Z', {'FAKE_DUMP_FAIL': '1'});

    expect(r.exitCode, isNot(0));
    expect('${r.stdout}${r.stderr}', isNot(contains('secret-host')));
    expect(stored(), before);
  });

  test('a failed upload deletes nothing', () async {
    put('src/story-audio/fam/u/one.m4a');
    for (var week = 1; week <= 9; week++) {
      await ok('2026-01-0${week}T024100Z');
    }
    final before = stored();
    put('src/story-audio/fam/u/two.m4a');
    put('bin/age', '#!/usr/bin/env bash\nexit 1\n');
    Process.runSync('chmod', ['+x', '${root.path}/bin/age']);

    final r = await backup('2026-12-13T024100Z');

    expect(r.exitCode, isNot(0));
    expect(stored(), before);
  });

  test('zero stories after some stops the run; allow_fewer passes', () async {
    await ok('2026-12-06T024100Z');
    final before = stored();

    final r = await backup('2026-12-13T024100Z', {'FAKE_STORIES': '0'});

    expect(r.exitCode, isNot(0));
    expect(r.stderr, contains('stories fell from 2 to 0'));
    expect(stored(), before);

    // On GitHub the reason is an annotation, which must go to stdout.
    final onGitHub = await backup('2026-12-13T024100Z', {
      'FAKE_STORIES': '0',
      'GITHUB_ACTIONS': 'true',
    });
    expect(onGitHub.exitCode, isNot(0));
    expect(
      onGitHub.stdout,
      contains('::error title=Backup::stories fell from 2 to 0'),
    );
    expect(stored(), before);

    await ok('2026-12-13T024100Z', {
      'FAKE_STORIES': '0',
      'BACKUP_ALLOW_FEWER': 'true',
    });
  });

  test('old runs go, and files only they used', () async {
    put('src/story-audio/fam/u/gone.m4a', 'deleted later');
    // Left over from a run that failed half way.
    put('dst/runs/2025-01-01T000000Z/db.tar.age');
    await ok('2025-01-05T024100Z');
    File('${root.path}/src/story-audio/fam/u/gone.m4a').deleteSync();
    put('src/story-audio/fam/u/kept.m4a');
    // Eight later weeks and six later months push the first run out.
    for (var month = 2; month <= 8; month++) {
      await ok('2025-0$month-05T024100Z');
    }
    await ok('2025-08-12T024100Z');
    await ok('2025-08-19T024100Z');

    final left = stored();
    expect(left.where((f) => f.startsWith('runs/2025-01')), isEmpty);
    expect(left.where((f) => f.contains('gone.m4a')), isEmpty);
    expect(left.where((f) => f.contains('kept.m4a')), hasLength(1));
    expect(left, contains('runs/2025-08-19T024100Z/manifest.json'));
  });

  group('retention', () {
    Future<List<String>> deletions(String current, List<String> ids) async {
      final process = await Process.start('bash', [
        'scripts/backup_retention.sh',
        current,
      ]);
      process.stdin.writeln(ids.join('\n'));
      await process.stdin.close();
      final out = await process.stdout
          .transform(const SystemEncoding().decoder)
          .join();
      expect(await process.exitCode, 0);
      return out.split('\n').where((l) => l.isNotEmpty).toList();
    }

    String id(DateTime d) => '${d.toIso8601String().substring(0, 10)}T024100Z';

    // 60 Sundays, the newest 2026-12-20.
    final sundays = [
      for (var i = 0; i < 60; i++)
        id(DateTime.utc(2026, 12, 20).subtract(Duration(days: 7 * i))),
    ];

    test('keeps 8 weekly and 6 monthly', () async {
      final dropped = await deletions(sundays.first, sundays);
      final kept = sundays.where((s) => !dropped.contains(s)).toList();

      expect(kept.take(8), sundays.take(8));
      // Months 12 and 11 are already covered by the weekly ones (which reach
      // November 1st); then the last Sunday of October, September, August and
      // July.
      expect(kept.skip(8).map((s) => s.substring(0, 10)), [
        '2026-10-25',
        '2026-09-27',
        '2026-08-30',
        '2026-07-26',
      ]);
    });

    test('several runs in one week count once', () async {
      final ids = [
        '2026-12-14T100000Z',
        '2026-12-20T100000Z',
        '2026-12-20T090000Z',
      ];
      expect(await deletions(ids[1], ids), [
        '2026-12-20T090000Z',
        '2026-12-14T100000Z',
      ]);
    });

    test('never the newest or the current run', () async {
      final dropped = await deletions(sundays.last, sundays);
      expect(dropped, isNot(contains(sundays.first)));
      expect(dropped, isNot(contains(sundays.last)));
    });

    test('a run that failed deletes nothing', () async {
      expect(await deletions('', sundays), isEmpty);
    });

    test('junk lines are never ids', () async {
      expect(
        await deletions(sundays.first, ['../../x', r'$(rm -rf /)', '']),
        isEmpty,
      );
    });
  });

  test('no secrets: the workflow is a green no-op that names them', () async {
    final yaml = File('.github/workflows/backup.yml').readAsStringSync();
    // The check step's script, as CI would run it.
    final script = yaml
        .split('        run: |\n')[1]
        .split('\n\n      - uses:')
        .first
        .replaceAll(RegExp('^ {10}', multiLine: true), '');
    final output = File('${root.path}/output')..createSync();
    final names = RegExp(
      r'\b(BACKUP_[A-Z0-9_]+|SUPABASE_DB_PASSWORD)\b',
    ).allMatches(script).map((m) => m[0]!);

    final r = await Process.run(
      'bash',
      ['-e', '-c', script],
      environment: {
        for (final name in names) name: '',
        'GITHUB_OUTPUT': output.path,
      },
    );

    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(r.stdout, contains('::notice'));
    expect(r.stdout, contains('BACKUP_AGE_RECIPIENT'));
    expect(output.readAsStringSync().trim(), 'ready=false');
    // Every later step waits for it.
    expect(
      RegExp(
        "if: steps.config.outputs.ready == 'true'",
      ).allMatches(yaml).length,
      3,
    );
  });

  test('symbol upload is skipped without the Sentry secrets', () async {
    final r = await Process.run(
      'bash',
      ['scripts/upload_symbols.sh'],
      environment: {
        'SENTRY_AUTH_TOKEN': '',
        'SENTRY_ORG': '',
        'SENTRY_PROJECT': '',
      },
    );
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(r.stdout, contains('symbols not uploaded'));
  });
}
