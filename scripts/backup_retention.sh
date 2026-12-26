#!/usr/bin/env bash
# Which backup runs to delete (docs/release.md → "Backups").
#
#   backup_retention.sh CURRENT_RUN_ID < run-ids
#
# Run ids are UTC stamps (2026-12-27T023700Z), one per line: the successful
# runs. Prints the ids to delete. Kept: the newest run of each of the latest
# 8 weeks that have one, the newest of each of the latest 6 months that have
# one, the newest run of all and CURRENT_RUN_ID. With no CURRENT_RUN_ID (the
# current run did not succeed) nothing is deleted.
#
# No `date -d`: it differs between Linux and macOS.
set -euo pipefail

retention_deletions() {
  local current=${1:-}
  if [ -z "$current" ]; then
    cat >/dev/null # read it all, or the sender gets a broken pipe
    return 0
  fi
  { grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}Z$' || true; } | sort -r -u |
    awk -v current="$current" '
      # Days since 1970-01-01 (H. Hinnant, "days_from_civil").
      function days(y, m, d,   era, yoe, doy) {
        if (m <= 2) y--
        era = int(y / 400)
        yoe = y - era * 400
        doy = int((153 * ((m + 9) % 12) + 2) / 5) + d - 1
        return era * 146097 + yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy - 719468
      }
      {
        # 1970-01-01 was a Thursday: +3 starts the weeks on Monday.
        week = int((days(substr($0, 1, 4) + 0, substr($0, 6, 2) + 0, substr($0, 9, 2) + 0) + 3) / 7)
        month = substr($0, 1, 7)
        keep = (NR == 1 || $0 == current)
        if (!(week in seen_week) && weeks < 8) { seen_week[week] = 1; weeks++; keep = 1 }
        if (!(month in seen_month) && months < 6) { seen_month[month] = 1; months++; keep = 1 }
        if (!keep) print
      }
    '
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  retention_deletions "${1:-}"
fi
