#!/usr/bin/env bash
# Waits until Apple has accepted an uploaded iOS build, and fails if it didn't.
#
# An upload that succeeds is not an accepted build: Apple checks it afterwards
# and rejects it by email only (0.19.0–0.21.0: error 90683, a missing purpose
# string in Info.plist), so testers get nothing while the release looks green.
#
#   BUNDLE_ID, VERSION, BUILD   the build to look for
#   APP_STORE_CONNECT_*         the API key (docs/release.md)
#   WAIT_MINUTES (45), POLL_SECONDS (60)
set -euo pipefail

: "${BUNDLE_ID:?}" "${VERSION:?}" "${BUILD:?}"
wait_minutes=${WAIT_MINUTES:-45}
poll=${POLL_SECONDS:-60}
deadline=$((SECONDS + wait_minutes * 60))
where="App Store Connect → the app → TestFlight → Build Uploads"

app=
state=NOT_LISTED
while :; do
  # A failed call (network, Apple busy) counts as "not known yet".
  if [ -z "$app" ]; then
    app=$(app-store-connect apps list --json \
      --bundle-id-identifier "$BUNDLE_ID" |
      jq -r --arg id "$BUNDLE_ID" \
        'map(select(.attributes.bundleId == $id))[0].id // empty') || app=
  fi
  if [ -n "$app" ]; then
    found=$(app-store-connect builds list --json --app-id "$app" \
      --pre-release-version "$VERSION" --build-version-number "$BUILD" |
      jq -r '.[0].attributes.processingState // "NOT_LISTED"') || found=
    state=${found:-$state}
  fi
  echo "$VERSION ($BUILD): $state"
  case $state in
    VALID) exit 0 ;;
    INVALID | FAILED)
      echo "::error::Apple rejected $VERSION ($BUILD). The reason is in $where."
      exit 1 ;;
  esac
  [ "$SECONDS" -lt "$deadline" ] || break
  sleep "$poll"
done
echo "::error::Apple hasn't accepted $VERSION ($BUILD) after $wait_minutes minutes ($state). It was probably rejected: see $where. If it is still processing there, re-run this job later."
exit 1
