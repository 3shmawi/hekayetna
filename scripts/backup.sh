#!/usr/bin/env bash
# Weekly backup of the database and both storage buckets to Cloudflare R2,
# encrypted with age before it leaves the machine (spec 18 §3;
# docs/release.md → "Backups" has the setup and the restore drill).
#
# Environment (all required unless noted):
#   BACKUP_DB_URL        session-pooler URL WITHOUT the password
#   PGPASSWORD           the database password
#   BACKUP_AGE_RECIPIENT age PUBLIC key; the private key never comes here
#   BACKUP_SRC           rclone remote holding the buckets, e.g. "src:"
#   BACKUP_DST           rclone remote path for the backups, e.g. "dst:bucket"
#   BACKUP_ALLOW_FEWER   "true": accept a count that fell to zero (optional)
#   BACKUP_RUN_ID        overrides the UTC stamp (tests)
# The remotes themselves are set with rclone's RCLONE_CONFIG_* variables.
#
# Layout in BACKUP_DST:
#   files/<bucket>/<path>.<size>-<time>.age  each stored file once (encrypted)
#   runs/<id>/db.tar.age                     the database dump (encrypted)
#   runs/<id>/files.txt                      which files/ this run refers to
#   runs/<id>/manifest.json                  counts; written last = success
#
# The log is public: it shows counts and sizes only. Tool output, which can
# hold paths or rows, goes to a file that is never printed.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=scripts/backup_retention.sh
. "$here/backup_retention.sh"

buckets="story-audio family-photos"
tab=$(printf '\t')

: "${BACKUP_DB_URL:?not set}" "${BACKUP_AGE_RECIPIENT:?not set}"
: "${BACKUP_SRC:?not set}" "${BACKUP_DST:?not set}"
dst=${BACKUP_DST%/}
run=${BACKUP_RUN_ID:-$(date -u +%Y-%m-%dT%H%M%SZ)}

umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
log="$work/tools.log"
mkdir "$work/db"

fail() {
  if [ "${GITHUB_ACTIONS:-}" = true ]; then
    echo "::error title=Backup::$1"
  else
    echo "error: $1" >&2
  fi
  exit 1
}

# quiet "what" command…  — nothing the command prints reaches the log, and it
# can't read the list the loop around it is working through.
quiet() {
  local what=$1
  shift
  "$@" </dev/null >>"$log" 2>&1 || fail "$what failed (details are not logged: they can hold names or paths; run the script locally to see them)"
}

sha() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

size() { wc -c <"$1" | tr -d ' '; }

# Rows of a table in a `pg_dump` data file (COPY format). Fails when the
# table is not in the dump at all: an empty table still has its COPY block.
rows() {
  awk -v head="COPY \"$1\".\"$2\" " '
    index($0, head) == 1 { inside = 1; found = 1; next }
    inside && $0 == "\\." { inside = 0 }
    inside { n++ }
    END { if (!found) exit 3; print n + 0 }
  ' "$work/db/data.sql"
}

# ---- 1. database, as the official "Backup and Restore using the CLI" guide
dump() {
  local file=$1
  shift
  quiet "Database dump ($file)" supabase db dump --db-url "$BACKUP_DB_URL" \
    -f "$work/db/$file" "$@"
  [ -s "$work/db/$file" ] || fail "Database dump ($file) is empty"
}
dump roles.sql --role-only
dump schema.sql
dump data.sql --use-copy --data-only \
  -x storage.buckets_vectors -x storage.vector_indexes
dump history_schema.sql --schema supabase_migrations
dump history_data.sql --use-copy --data-only --schema supabase_migrations

stories=$(rows public stories) || fail "The dump has no public.stories table"
users=$(rows auth users) || fail "The dump has no auth.users table"

# ---- 2. what is in the buckets (read only) and in the backup
: >"$work/source"
story_audio=0
family_photos=0
for bucket in $buckets; do
  # The server's upload time: asking for the original one costs a request per file.
  rclone lsf -R --files-only --use-server-modtime --format pst --separator "$tab" \
    "${BACKUP_SRC}${bucket}" >"$work/list" 2>>"$log" ||
    fail "Listing a storage bucket failed"
  n=$(awk 'END { print NR }' "$work/list")
  case $bucket in
    story-audio) story_audio=$n ;;
    family-photos) family_photos=$n ;;
  esac
  # path, then the key it has in the backup. A file that changes gets a new
  # key, so older runs keep pointing at what they saw.
  awk -F "$tab" -v b="$bucket" '{
    stamp = $3; gsub(/[^0-9]/, "", stamp)
    printf "%s/%s\tfiles/%s/%s.%s-%s.age\n", b, $1, b, $1, $2, stamp
  }' "$work/list" >>"$work/source"
done
rclone lsf -R --files-only "$dst" >"$work/existing" 2>>"$log" ||
  fail "Listing the backup bucket failed"

# ---- 3. stop before writing anything if the counts look wrong
last=$(sed -n 's#^runs/\([^/]*\)/manifest\.json$#\1#p' "$work/existing" | sort | tail -n 1)
if [ -n "$last" ]; then
  rclone cat "$dst/runs/$last/manifest.json" >"$work/last.json" 2>>"$log" ||
    fail "Reading the last manifest failed"
  for pair in "stories:$stories" "users:$users" \
    "story_audio:$story_audio" "family_photos:$family_photos"; do
    name=${pair%:*}
    now=${pair#*:}
    before=$(sed -n "s/.*\"$name\": *\([0-9][0-9]*\).*/\1/p" "$work/last.json")
    [ -n "$before" ] || fail "The last manifest has no count for $name"
    if [ "$now" -eq 0 ] && [ "$before" -gt 0 ] && [ "${BACKUP_ALLOW_FEWER:-}" != true ]; then
      fail "$name fell from $before to 0. Nothing was written or deleted. If this is right, run the workflow by hand with allow_fewer."
    fi
  done
fi
echo "Counts: $stories stories, $users accounts, $story_audio audio files, $family_photos photos"

# ---- 4. new files, encrypted here, then uploaded
cut -f2 "$work/source" | sort >"$work/wanted"
sort "$work/existing" >"$work/have"
comm -23 "$work/wanted" "$work/have" >"$work/missing"
uploaded=0
bytes=0
while IFS="$tab" read -r path key; do
  grep -qxF -- "$key" "$work/missing" || continue
  quiet "Downloading a file" rclone copyto "${BACKUP_SRC}${path}" "$work/plain"
  quiet "Encrypting a file" age -r "$BACKUP_AGE_RECIPIENT" -o "$work/sealed" "$work/plain"
  quiet "Uploading a file" rclone copyto "$work/sealed" "$dst/$key"
  uploaded=$((uploaded + 1))
  bytes=$((bytes + $(size "$work/sealed")))
  rm -f "$work/plain" "$work/sealed"
done <"$work/source"
echo "Files: $uploaded new ($bytes bytes), $(($(awk 'END { print NR }' "$work/wanted") - uploaded)) already there"

# ---- 5. the database, the file list and, last, the manifest
(cd "$work/db" && for f in *.sql; do printf '%s  %s\n' "$(sha "$f")" "$f"; done >SHA256SUMS)
quiet "Packing the dump" tar -cf "$work/db.tar" -C "$work/db" .
quiet "Encrypting the dump" age -r "$BACKUP_AGE_RECIPIENT" -o "$work/db.tar.age" "$work/db.tar"
printf '{"run": "%s", "stories": %s, "users": %s, "story_audio": %s, "family_photos": %s, "db_bytes": %s, "db_sha256": "%s", "files_sha256": "%s"}\n' \
  "$run" "$stories" "$users" "$story_audio" "$family_photos" \
  "$(size "$work/db.tar.age")" "$(sha "$work/db.tar.age")" "$(sha "$work/wanted")" \
  >"$work/manifest.json"
quiet "Uploading the dump" rclone copyto "$work/db.tar.age" "$dst/runs/$run/db.tar.age"
quiet "Uploading the file list" rclone copyto "$work/wanted" "$dst/runs/$run/files.txt"
quiet "Uploading the manifest" rclone copyto "$work/manifest.json" "$dst/runs/$run/manifest.json"
echo "Database: $(size "$work/db.tar.age") bytes encrypted"

# ---- 6. retention, only now that this run is complete
sed -n 's#^runs/\([^/]*\)/manifest\.json$#\1#p' "$work/existing" >"$work/runs"
echo "$run" >>"$work/runs"
retention_deletions "$run" <"$work/runs" >"$work/drop-runs"

# Runs without a manifest are leftovers of runs that failed half way.
sed -n 's#^runs/\([^/]*\)/.*#\1#p' "$work/existing" | sort -u |
  while read -r id; do
    grep -qxF -- "$id" "$work/runs" || echo "$id"
  done >>"$work/drop-runs"

dropped=0
while read -r id; do
  [ "$id" != "$run" ] || continue
  # The manifest goes first: a half-deleted run no longer counts.
  awk -v p="runs/$id/" 'index($0, p) == 1' "$work/existing" |
    awk '{ print (/manifest\.json$/ ? 0 : 1) "\t" $0 }' | sort | cut -f2- >"$work/old"
  while read -r key; do
    quiet "Deleting an old run" rclone deletefile "$dst/$key"
  done <"$work/old"
  dropped=$((dropped + 1))
done <"$work/drop-runs"

# Files no kept run refers to (deleted stories leave the backup with the last
# run that saw them). If any list can't be read, keep every file.
cp "$work/wanted" "$work/keep"
while read -r id; do
  [ "$id" != "$run" ] || continue
  grep -qxF -- "$id" "$work/drop-runs" && continue
  rclone cat "$dst/runs/$id/files.txt" </dev/null >>"$work/keep" 2>>"$log" ||
    fail "Reading an old file list failed; no files were deleted"
done <"$work/runs"
sort -u "$work/keep" >"$work/keep.sorted"
grep '^files/' "$work/have" >"$work/stored" || true
comm -23 "$work/stored" "$work/keep.sorted" >"$work/drop-files"
removed=0
while read -r key; do
  quiet "Deleting an unused file" rclone deletefile "$dst/$key"
  removed=$((removed + 1))
done <"$work/drop-files"
echo "Retention: $dropped old runs and $removed unused files deleted"
