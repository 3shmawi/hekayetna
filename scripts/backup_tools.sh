#!/usr/bin/env bash
# Installs the backup job's tools into DIR (Linux x86_64): exact versions,
# each download checked against a known SHA-256 before it is unpacked.
#
#   scripts/backup_tools.sh DIR
#
# Versions and checksums: docs/release.md → "Pinned tools". Supabase and
# rclone publish these sums with the release; age publishes none, so its sum
# is the one computed from the release file on 2026-12-25.
set -euo pipefail

bin=${1:?usage: scripts/backup_tools.sh DIR}
mkdir -p "$bin"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

get() { # url sha256 file
  curl --fail --silent --show-error --location --retry 3 -o "$tmp/$3" "$1"
  echo "$2  $tmp/$3" | sha256sum --check --quiet
}

gh=https://github.com
get "$gh/supabase/cli/releases/download/v2.120.0/supabase_2.120.0_linux_amd64.tar.gz" \
  7074584113aa00495beeac661c41fb09f1ddd0a483cd7333894b0d080086dc6e supabase.tgz
get "$gh/rclone/rclone/releases/download/v1.76.1/rclone-v1.76.1-linux-amd64.zip" \
  76e009a1d5d9325eeec3f9e0f6140c48f7b06a8cc66cec4d8ce8f1024ffa6c31 rclone.zip
get "$gh/FiloSottile/age/releases/download/v1.4.0/age-v1.4.0-linux-amd64.tar.gz" \
  63d2f666efd5456eff86c956449ecb322f2b6eb6c5a5af4714ebb318650867cd age.tgz

tar -xzf "$tmp/supabase.tgz" -C "$bin" supabase supabase-go
tar -xzf "$tmp/age.tgz" -C "$tmp" age/age
mv "$tmp/age/age" "$bin/age"
unzip -q -j "$tmp/rclone.zip" 'rclone-v1.76.1-linux-amd64/rclone' -d "$bin"
chmod +x "$bin/supabase" "$bin/supabase-go" "$bin/rclone" "$bin/age"
