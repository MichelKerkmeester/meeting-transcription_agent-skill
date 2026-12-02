#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI STATUS CHECK
# ───────────────────────────────────────────────────────────────
# Read-only health check of the operator's Muesli library: app, CLI,
# database, recordings, folders, templates, vocabulary and privacy settings.
# Opens the database read-only and never prints a config value that is a key.
#
# Usage: status.sh
#
# Exit Codes:
#   0 - Every check is ok
#   1 - At least one check failed

set -euo pipefail

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

readonly APP="/Applications/Muesli.app"
readonly CLI="${APP}/Contents/MacOS/muesli-cli"
readonly SUPPORT="${HOME}/Library/Application Support/Muesli"
readonly DB="${SUPPORT}/muesli.db"
readonly CONFIG="${SUPPORT}/config.json"
# The two places the operator approved on 2026-12-01: the filing hook and the
# notes export folder, both inside this skill's own folder.
SKILL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly SKILL_ROOT
readonly HOOK="${SKILL_ROOT}/scripts/file_new_meeting.py"
readonly EXPORT_DIR="${SKILL_ROOT}/meeting-notes"

failures=0

# ───────────────────────────────────────────────────────────────
# 2. UTILITY FUNCTIONS
# ───────────────────────────────────────────────────────────────

ok() { printf 'ok    %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; failures=$((failures + 1)); }
query() { sqlite3 -readonly "file:${DB}?mode=ro" "$1"; }

# ───────────────────────────────────────────────────────────────
# 3. CHECKS
# ───────────────────────────────────────────────────────────────

if [[ -d "${APP}" ]]; then
    version="$(defaults read "${APP}/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo unknown)"
    if pgrep -x Muesli >/dev/null; then state="running"; else state="closed"; fi
    ok "app: Muesli ${version}, ${state}"
else
    bad "app: ${APP} is missing"
fi

# Capture first: grep -q exiting early under pipefail would fail the pipe on SIGPIPE.
cli_info="$([[ -x "${CLI}" ]] && "${CLI}" info 2>/dev/null || true)"
if [[ "${cli_info}" == *'"databaseExists" : true'* ]]; then
    ok "cli: muesli-cli info reports the database"
else
    bad "cli: muesli-cli missing or cannot see the database"
fi

if [[ -f "${DB}" ]] && [[ "$(query 'PRAGMA quick_check;')" == "ok" ]]; then
    total="$(query 'SELECT count(*) FROM meetings WHERE deleted_at IS NULL;')"
    unfiled="$(query 'SELECT count(*) FROM meetings WHERE deleted_at IS NULL AND folder_id IS NULL;')"
    ok "database: ${total} meetings, ${unfiled} unfiled, quick_check ok"
else
    bad "database: ${DB} missing or quick_check failed"
fi

if [[ -f "${DB}" ]]; then
    missing=0
    with_audio=0
    while IFS= read -r path; do
        [[ -z "${path}" ]] && continue
        with_audio=$((with_audio + 1))
        [[ -f "${path}" ]] || missing=$((missing + 1))
    done < <(query "SELECT saved_recording_path FROM meetings WHERE deleted_at IS NULL AND saved_recording_path IS NOT NULL;")
    if [[ "${missing}" -eq 0 ]]; then
        ok "recordings: ${with_audio} meetings with audio, none missing"
    else
        bad "recordings: ${missing} of ${with_audio} audio files are missing"
    fi

    printf 'ok    folders:\n'
    query "SELECT '        ' || CASE WHEN f.parent_id IS NULL THEN '' ELSE p.name || ' / ' END || f.name || ' (' ||
             (SELECT count(*) FROM meetings m WHERE m.folder_id = f.id AND m.deleted_at IS NULL) || ')'
           FROM meeting_folders f LEFT JOIN meeting_folders p ON p.id = f.parent_id
           ORDER BY coalesce(f.parent_id, f.id), f.parent_id IS NOT NULL, f.sort_order;"
fi

if [[ -f "${CONFIG}" ]]; then
    # Only named, non-secret keys are read; config.json also holds API keys.
    summary="$(python3 -I - "${CONFIG}" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
names = [t.get("name") for t in cfg.get("custom_meeting_templates") or []]
default = cfg.get("default_meeting_template_id")
default_name = next((t.get("name") for t in cfg.get("custom_meeting_templates") or [] if t.get("id") == default), default)
print("|".join([
    ",".join(names),
    str(default_name),
    str(len(cfg.get("custom_words") or [])),
    str(cfg.get("time_turner_enabled")),
    str(cfg.get("icloud_sync_enabled")),
    str(cfg.get("meeting_summary_backend")),
    str(cfg.get("meeting_hook_enabled")),
    str(cfg.get("meeting_hook_path") or ""),
    str(cfg.get("auto_export_markdown_enabled")),
    str(cfg.get("auto_export_markdown_folder_path") or ""),
]))
PY
)"
    IFS='|' read -r templates default words time_turner icloud backend hook hook_path export_on export_path <<<"${summary}"
    if [[ "${templates}" == *"Barter Meeting"* && "${templates}" == *"Barter Daily"* ]]; then
        ok "templates: ${templates}; default ${default}; summaries via ${backend}"
    else
        bad "templates: Barter templates missing (found: ${templates:-none}); restore from assets/"
    fi
    ok "vocabulary: ${words} custom words"
    if [[ "${time_turner}" == "False" && "${icloud}" == "False" ]]; then
        ok "privacy: Time Turner and iCloud sync are off"
    else
        bad "privacy: Time Turner ${time_turner}, iCloud sync ${icloud}; both stay off unless the operator said yes"
    fi
    if [[ "${hook}" == "False" ]]; then
        ok "hook: off"
    elif [[ "${hook_path}" == "${HOOK}" && -x "${HOOK}" ]]; then
        ok "hook: on, files new meetings with scripts/file_new_meeting.py"
    else
        bad "hook: on with ${hook_path:-no path}; only scripts/file_new_meeting.py, executable, is approved"
    fi
    if [[ "${export_on}" == "False" ]]; then
        ok "export: off"
    elif [[ "${export_path}" == "${EXPORT_DIR}" ]]; then
        ok "export: on, notes to meeting-notes/"
    else
        bad "export: on to ${export_path:-no folder}; only this folder's meeting-notes/ is approved"
    fi
else
    bad "config: ${CONFIG} is missing"
fi

if [[ "${failures}" -eq 0 ]]; then exit 0; fi
exit 1
