#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI MEETING COLLECTOR
# ───────────────────────────────────────────────────────────────

"""
Read-only digest of Muesli meetings, the input for recaps, action-item
roll-ups and filing decisions.

Usage: python3 -I collect_meetings.py [--from YYYY-MM-DD] [--to YYYY-MM-DD]
           [--folder NAME] [--person NAME] [--unfiled] [--open-actions]
           [--full] [--format markdown|json] [--db PATH]
Output: one block per meeting (newest first) on stdout; exit 0, or 1 on bad input.

Options:
    --from / --to   Local calendar dates, inclusive. Default: no date limit.
    --folder        Folder name or "Parent / Child" path; a parent includes its children.
    --person        Display name of a participant, case-insensitive.
    --unfiled       Only meetings that sit in no folder.
    --open-actions  Only unticked "- [ ]" lines: the summary's Action Items section
                    and anywhere in the operator's written notes.
    --full          The whole summary and written notes instead of the recap sections.
    --format        markdown (default) or json.
    --db            Another muesli.db, such as a backup copy. Default: the live library.
"""

import argparse
import json
import sqlite3
import sys
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

DB_PATH = Path.home() / "Library/Application Support/Muesli/muesli.db"

# The sections a recap needs, as headed by Muesli's Auto template and the two
# Barter templates. Quotes, feedback and Slack notes are left to --full.
RECAP_SECTIONS = [
    "Meeting Summary", "Key Discussion Points", "Progress Updates", "Blockers",
    "Decisions Made", "Action Items",
]

# Headings that hold action items in some templates. --open-actions reads only
# "Action Items", so the collector warns instead of dropping them silently.
UNREAD_ACTION_SECTIONS = ("Commitments", "Next Steps", "Decision and Next Steps")

# ───────────────────────────────────────────────────────────────
# 2. DATA ACCESS
# ───────────────────────────────────────────────────────────────


def connect_read_only(path: Path) -> sqlite3.Connection:
    """Open the library read-only, so a running Muesli is never disturbed."""
    if not path.exists():
        raise SystemExit(f"Error: Muesli database not found at {path}")
    return sqlite3.connect(f"file:{path}?mode=ro", uri=True)


def folder_paths(db: sqlite3.Connection) -> Dict[int, str]:
    """Map folder id to its display path, such as 'Daily / Product'."""
    rows = db.execute("SELECT id, name, parent_id FROM meeting_folders").fetchall()
    by_id = {fid: (name, parent) for fid, name, parent in rows}
    paths: Dict[int, str] = {}
    for fid in by_id:
        parts, current, seen = [], fid, set()
        while current is not None and current in by_id and current not in seen:
            seen.add(current)
            name, current = by_id[current]
            parts.append(name)
        paths[fid] = " / ".join(reversed(parts))
    return paths


def participants(db: sqlite3.Connection) -> Dict[int, List[str]]:
    """Map meeting id to the names of its visible participants, in order."""
    result: Dict[int, List[str]] = {}
    for mid, name in db.execute(
        "SELECT meeting_id, display_name FROM meeting_participants "
        "WHERE is_suppressed = 0 ORDER BY meeting_id, insertion_order"
    ):
        result.setdefault(mid, []).append(name)
    return result


# ───────────────────────────────────────────────────────────────
# 3. NOTES PARSING
# ───────────────────────────────────────────────────────────────


def split_sections(notes: str) -> Dict[str, str]:
    """Split a notes document on its '## ' headings."""
    sections: Dict[str, str] = {}
    current: Optional[str] = None
    lines: List[str] = []
    for line in (notes or "").splitlines():
        if line.startswith("## "):
            if current is not None:
                sections[current] = "\n".join(lines).strip()
            current, lines = line[3:].strip(), []
        elif current is not None:
            lines.append(line)
    if current is not None:
        sections[current] = "\n".join(lines).strip()
    return sections


def open_actions(sections: Dict[str, str], manual: str) -> List[str]:
    # Written notes have no fixed headings, so any unticked box there counts.
    """List the unticked action items of one meeting.

    Args:
        sections: The summary split by heading, from split_sections().
        manual: The operator's written notes, or None.

    Returns:
        The summary's open items, then the written notes' open items.
    """
    summary = [
        line.strip() for line in sections.get("Action Items", "").splitlines()
        if line.strip().startswith("- [ ]")
    ]
    written = [
        f"{line.strip()} (written notes)" for line in (manual or "").splitlines()
        if line.strip().startswith("- [ ]")
    ]
    return summary + written


# ───────────────────────────────────────────────────────────────
# 4. SELECTION
# ───────────────────────────────────────────────────────────────


def parse_day(value: Optional[str], name: str) -> Optional[date]:
    """Parse an inclusive local calendar date, or exit on a bad value.

    Args:
        value: The option value, or None when it was not given.
        name: The option name without dashes, for the error message.

    Returns:
        The date, or None when no value was given.
    """
    if value is None:
        return None
    try:
        return date.fromisoformat(value)
    except ValueError:
        raise SystemExit(f"Error: --{name} must be YYYY-MM-DD, got {value!r}")


def collect(args: argparse.Namespace) -> List[dict]:
    """Read the meetings that match the filters, newest first.

    Args:
        args: The parsed command line.

    Returns:
        One dict per meeting with its folder, people, recap sections and open items.
    """
    start, end = parse_day(args.date_from, "from"), parse_day(args.date_to, "to")
    if start and end and start > end:
        raise SystemExit("Error: --from is after --to")
    db = connect_read_only(Path(args.db) if args.db else DB_PATH)
    paths = folder_paths(db)
    people = participants(db)

    folder_ids = None
    if args.folder:
        wanted = args.folder.strip().lower()
        roots = [fid for fid, p in paths.items() if p.lower() == wanted or p.lower().split(" / ")[-1] == wanted]
        if not roots:
            raise SystemExit(f"Error: no folder named {args.folder!r}. Folders: {sorted(paths.values())}")
        prefixes = [paths[fid].lower() for fid in roots]
        folder_ids = {
            fid for fid, p in paths.items()
            if any(p.lower() == x or p.lower().startswith(x + " / ") for x in prefixes)
        }

    meetings = []
    for mid, title, start_time, duration, folder_id, notes, manual in db.execute(
        "SELECT id, title, start_time, duration_seconds, folder_id, formatted_notes, manual_notes "
        "FROM meetings WHERE deleted_at IS NULL ORDER BY julianday(start_time) DESC, id DESC"
    ):
        local = datetime.strptime(start_time, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc).astimezone()
        if (start and local.date() < start) or (end and local.date() > end):
            continue
        if args.unfiled and folder_id is not None:
            continue
        if folder_ids is not None and folder_id not in folder_ids:
            continue
        names = people.get(mid, [])
        if args.person and args.person.lower() not in (n.lower() for n in names):
            continue
        sections = split_sections(notes)
        for heading in UNREAD_ACTION_SECTIONS:
            if sections.get(heading):
                print(
                    f'Warning: meeting {mid} has a "{heading}" section that '
                    '--open-actions does not read. Only "Action Items" is.',
                    file=sys.stderr,
                )
        recap = {k: sections[k] for k in RECAP_SECTIONS if sections.get(k)}
        if (manual or "").strip():
            recap["Written notes"] = manual.strip()
        meetings.append({
            "id": mid,
            "title": title,
            "start": local.strftime("%Y-%m-%d %H:%M"),
            "minutes": round((duration or 0) / 60),
            "folder": paths.get(folder_id, "(no folder)") if folder_id is not None else "(no folder)",
            "people": names,
            "sections": recap,
            "open_actions": open_actions(sections, manual),
            "notes": "\n\n".join(
                p for p in [(notes or "").strip(), (manual or "").strip() and "## Written notes\n\n" + manual.strip()]
                if p
            ),
        })
    db.close()
    return meetings


# ───────────────────────────────────────────────────────────────
# 5. OUTPUT
# ───────────────────────────────────────────────────────────────


def render_markdown(meetings: List[dict], args: argparse.Namespace) -> str:
    """Format meetings as one Markdown block each.

    Args:
        meetings: The output of collect().
        args: The parsed command line, for --open-actions and --full.

    Returns:
        The text to print, or a line saying nothing matched.
    """
    if not meetings:
        return "No meetings match."
    out = []
    for m in meetings:
        head = f"### {m['start']} · {m['title']} (id {m['id']}, {m['minutes']} min, {m['folder']})"
        people = f"People: {', '.join(m['people']) or 'none recorded'}"
        if args.open_actions:
            if m["open_actions"]:
                out.append("\n".join([head, people, *m["open_actions"]]))
            continue
        body = m["notes"].strip() if args.full else "\n\n".join(f"**{k}**\n{v}" for k, v in m["sections"].items())
        out.append("\n".join([head, people, "", body or "(no notes)"]))
    return "\n\n".join(out) if out else "No open action items."


def main() -> int:
    """Parse the command line and print the digest.

    Returns:
        0, since bad input exits through SystemExit.
    """
    parser = argparse.ArgumentParser(description="Read-only digest of Muesli meetings.")
    parser.add_argument("--from", dest="date_from")
    parser.add_argument("--to", dest="date_to")
    parser.add_argument("--folder")
    parser.add_argument("--person")
    parser.add_argument("--unfiled", action="store_true")
    parser.add_argument("--open-actions", action="store_true")
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--format", choices=["markdown", "json"], default="markdown")
    parser.add_argument("--db")
    args = parser.parse_args()

    meetings = collect(args)
    if args.open_actions:
        meetings = [m for m in meetings if m["open_actions"]]
    if args.format == "json":
        for m in meetings:
            if not args.full:
                m.pop("notes")
        print(json.dumps(meetings, indent=2, ensure_ascii=False))
    else:
        print(render_markdown(meetings, args))
    return 0


if __name__ == "__main__":
    sys.exit(main())
