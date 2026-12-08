#!/usr/bin/env bash
set -euo pipefail
umask 027

HOME_DIR=/home/serveragent
REPORTS="$HOME_DIR/reports/weekly"
ARCHIVE="$REPORTS/archive"
ENV_FILE=/etc/opencode/env
WEBHOOK_FILE="$HOME_DIR/.config/opencode/secrets/discord-webhook"
DB="$HOME_DIR/.local/share/opencode/opencode.db"
SERVER_URL=http://127.0.0.1:4096
SUDO=/run/wrappers/bin/sudo

CLEANUP_MODE=${CLEANUP_MODE:-report}
STALE_SESSION_DAYS=${STALE_SESSION_DAYS:-30}
STALE_TMP_DAYS=${STALE_TMP_DAYS:-7}
STALE_REPORT_DAYS=${STALE_REPORT_DAYS:-180}
NOW=$(date -u +%F)

mkdir -p "$REPORTS" "$ARCHIVE"

log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*" >>"$REPORTS/run.log"; }

if [[ ! -r "$ENV_FILE" ]]; then
  log "cannot read $ENV_FILE"
  exit 1
fi
# shellcheck disable=SC1090
source "$ENV_FILE"
export OPENCODE_PASSWORD="${OPENCODE_SERVER_PASSWORD:?missing server password}"
unset OPENCODE_SERVER_PASSWORD

oc() { opencode --server "$SERVER_URL" "$@"; }

db_size=$(stat -c %s "$DB" 2>/dev/null || echo 0)
sessions_total=$(sqlite3 "$DB" 'select count(*) from session;' 2>/dev/null || echo "?")
sessions_7d=$(sqlite3 "$DB" "select count(*) from session where time_updated > (strftime('%s','now') - 7*86400)*1000;" 2>/dev/null || echo "?")
newest=$(sqlite3 "$DB" "select datetime(max(time_updated)/1000,'unixepoch') from session;" 2>/dev/null || echo "?")

sqlite3 -json "$DB" "select id, title, datetime(time_updated/1000,'unixepoch') as updated from session where parent_id is null and (time_archived is null or time_archived = 0) and time_updated < (strftime('%s','now') - $STALE_SESSION_DAYS*86400)*1000 order by time_updated;" >"$REPORTS/stale-sessions.json" 2>/dev/null || printf '[]\n' >"$REPORTS/stale-sessions.json"

find /tmp/opencode -xdev -type f -mmin +"$((STALE_TMP_DAYS*1440))" 2>/dev/null | sort >"$REPORTS/stale-files.txt" || printf '' >"$REPORTS/stale-files.txt"

stale_sessions=$(jq 'length' "$REPORTS/stale-sessions.json" 2>/dev/null || echo "?")
stale_files=$(wc -l <"$REPORTS/stale-files.txt" 2>/dev/null || echo 0)

errs=$(journalctl -p err --since "7 days ago" --no-pager 2>/dev/null || true)
err_count=$(printf '%s\n' "$errs" | grep -c . || true)
err_tail=$(printf '%s\n' "$errs" | tail -n 15)

{
  echo "# Facts collected $NOW"
  echo
  echo "## Host"
  echo "- hostname: $(cat /proc/sys/kernel/hostname)"
  echo "- kernel: $(uname -r)"
  echo "- uptime: $(uptime -p 2>/dev/null || echo unknown)"
  echo "- load: $(cut -d' ' -f1-3 /proc/loadavg)"
  echo
  echo "## Memory"
  free -h 2>/dev/null || echo "not collected"
  echo
  echo "## Disk"
  df -h / /nix /srv /mnt/exthdd 2>/dev/null || df -h / /nix /srv 2>/dev/null || echo "not collected"
  echo
  echo "## Failed units"
  systemctl --failed --no-legend --plain 2>/dev/null || echo "not collected"
  echo
  echo "## Containers (rootful)"
  "$SUDO" -n podman ps --format '{{.Names}} {{.Status}}' 2>&1 || true
  echo
  echo "## Containers (rootless svc-podman)"
  "$SUDO" -n -u svc-podman env HOME=/srv/podman/home XDG_RUNTIME_DIR=/run/user/1002 podman ps --format '{{.Names}} {{.Status}}' 2>&1 || true
  echo
  echo "## Updates"
  echo "- autoUpgrade result: $(systemctl show -p Result --value nixos-upgrade.service 2>/dev/null || echo unknown)"
  echo "- autoUpgrade last run: $(systemctl show -p ExecMainExitTimestamp --value nixos-upgrade.service 2>/dev/null || echo unknown)"
  echo "- flake.lock mtime: $(stat -c %y /etc/nixos/flake.lock 2>/dev/null || echo unknown)"
  echo
  echo "## Recent errors (7d)"
  echo "- count: $err_count"
  echo '```'
  printf '%s\n' "$err_tail"
  echo '```'
  echo
  echo "## OpenCode"
  echo "- db size: $db_size bytes"
  echo "- sessions total: $sessions_total"
  echo "- sessions active in 7d: $sessions_7d"
  echo "- newest session update: $newest"
  echo "- stale sessions (>$STALE_SESSION_DAYS d): $stale_sessions"
  echo "- stale temp files (>$STALE_TMP_DAYS d): $stale_files"
  echo "- cleanup mode: $CLEANUP_MODE"
} >"$REPORTS/current-facts.md"

prompt="Produce this week's server report. Read ~/reports/weekly/current-facts.md, then ~/reports/weekly/latest.md if present, plus stale-sessions.json and stale-files.txt. Follow your instructions. Return only the report."
report=$(oc run --agent readonly --archived --title "Weekly report $NOW" "$prompt" 2>>"$REPORTS/run.log" | sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g' || true)
if [[ -z "${report//[[:space:]]/}" ]]; then
  log "readonly agent returned an empty report"
  exit 1
fi
printf '%s\n' "$report" >"$REPORTS/latest.md"
cp "$REPORTS/latest.md" "$ARCHIVE/$NOW.md"
log "report written: $(wc -c <"$REPORTS/latest.md") bytes"

if [[ -r "$WEBHOOK_FILE" ]]; then
  webhook=$(tr -d '\r\n' <"$WEBHOOK_FILE")
  # shellcheck disable=SC2016
  payload=$(jq -n --arg title "Weekly server report - $NOW" --arg desc "$report" '{embeds:[{title:$title,description:$desc,color:0x4cc9f0}]}')
  code=$(curl -sS -o /dev/null -w '%{http_code}' -H 'Content-Type: application/json' -d "$payload" "$webhook" 2>/dev/null || true)
  log "discord webhook status: $code"
else
  log "webhook file missing; report saved but not posted"
fi

if [[ "${SESSION_CLEANUP:-delete}" == "delete" ]]; then
  jq -r '.[].id' "$REPORTS/stale-sessions.json" 2>/dev/null | while read -r id; do
    if [[ -n "$id" ]]; then
      oc session delete "$id" >>"$REPORTS/run.log" 2>&1 || true
      log "pruned session $id"
    fi
  done
fi

if [[ "$CLEANUP_MODE" == "delete" ]]; then
  if [[ -s "$REPORTS/stale-files.txt" ]]; then
    xargs -r rm -f <"$REPORTS/stale-files.txt"
  fi
  find "$ARCHIVE" -type f -mtime +"$STALE_REPORT_DAYS" -delete 2>/dev/null || true
  log "cleanup mode delete: finished"
fi
