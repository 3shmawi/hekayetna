#!/usr/bin/env bash
# Runs one integration test file on a booted iOS simulator:
#   ./scripts/ios_integration_test.sh <test file> <simulator udid> <log file>
#
# `flutter test` reads the app's debug address from the simulator's log, which
# it starts to follow at the same moment as it launches the app. On a slow
# machine it can miss that line and then waits for ever (CI, 2026-12-24:
# 11 minutes at "Waiting for VM Service port", no test ran), or its debug
# service doesn't start. So connecting gets a limit and ONE more try.
# Only connecting: once the tool is connected, tests may have started, and
# whatever they do is the result. A failing test is never run again.
set -euo pipefail

file=${1:?test file}; udid=${2:?simulator udid}; log=${3:?log file}
connect_limit=${CONNECT_LIMIT:-150} # seconds from launch to connected
poll=${POLL:-2}

set -m # each background job gets its own process group, to stop it whole
: > "$log"

# 0/other = the tests' own exit code; 200 = never connected.
attempt() {
  local out=$1 pid status=0 launched=0
  : > "$out"
  flutter test -v --reporter expanded "$file" -d "$udid" --flavor dev \
    --dart-define-from-file=env/example.json --dart-define=BOOT_TRACE=true \
    > "$out" 2>&1 &
  pid=$!
  # To the screen and the kept log, live: a step that hits its time limit
  # still leaves its log.
  (tail -n +1 -f "$out" | tee -a "$log") &
  local tail_pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if grep -q 'Dart Development Service started at' "$out"; then break; fi
    if [ "$launched" -eq 0 ] && grep -q 'Waiting for VM Service port' "$out"; then
      launched=$SECONDS
    fi
    if [ "$launched" -ne 0 ] && [ $((SECONDS - launched)) -ge "$connect_limit" ]; then
      kill -TERM -- "-$pid" 2>/dev/null || true
      sleep "$poll"
      kill -KILL -- "-$pid" 2>/dev/null || true
      break
    fi
    sleep "$poll"
  done
  wait "$pid" 2>/dev/null || status=$?
  sleep 1
  kill -TERM -- "-$tail_pid" 2>/dev/null || true
  wait "$tail_pid" 2>/dev/null || true
  if [ "$status" -ne 0 ] && grep -q 'Waiting for VM Service port' "$out" \
    && ! grep -q 'Dart Development Service started at' "$out"; then
    return 200
  fi
  return "$status"
}

out=$(mktemp)
trap 'rm -f "$out"' EXIT
code=0
attempt "$out" || code=$?
if [ "$code" -eq 200 ]; then
  echo "::warning::flutter test never connected to the app for $file (no test ran); trying once more."
  xcrun simctl terminate "$udid" com.mohager.hekayetna.dev 2>/dev/null || true
  code=0
  attempt "$out" || code=$?
  if [ "$code" -eq 200 ]; then
    echo "::error::flutter test could not connect to the app twice for $file; no test ran."
    code=1
  fi
fi
exit "$code"
