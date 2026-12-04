#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI POST-MEETING FILING HOOK
# ───────────────────────────────────────────────────────────────

"""
File a newly finished meeting into its folder by the standing rules in
references/filing.md, then start export_notes.py in the background to move the
meeting's notes export into the matching folder under meeting-notes/. Muesli
runs this file after each recorded meeting and writes one JSON event to stdin:

    {"schemaVersion":1,"event":"meeting.completed","kind":"meeting","id":42,"completedAt":"..."}

Usage: file_new_meeting.py [--dry-run] [--db PATH] < event.json
Output: nothing on stdout (Muesli discards it). Every decision is appended to
        meeting-hook-filing.jsonl beside the database. Exit 0 when the meeting
        was filed or deliberately left unfiled, 1 on an error Muesli should log,
        2 on an event this script does not understand.

Options:
    --dry-run   Decide and journal, but write nothing to the database.
    --db        Another muesli.db, for testing on a copy. The journal lands beside it.
"""

import argparse
import json
import os
import re
import sqlite3
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable, Dict, List, Optional, Tuple

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

SUPPORT_DIR = Path.home() / "Library/Application Support/Muesli"
DB_PATH = SUPPORT_DIR / "muesli.db"
JOURNAL_NAME = "meeting-hook-filing.jsonl"
EXPORT_SCRIPT = Path(__file__).resolve().parent / "export_notes.py"
EXPORT_LOG_NAME = "meeting-hook-export.log"

REQUIRED_COLUMNS = {
    "meetings": {"id", "title", "folder_id", "updated_at", "sync_dirty", "deleted_at"},
    "meeting_folders": {"id", "name", "parent_id"},
    "meeting_participants": {"meeting_id", "display_name", "email_address", "is_suppressed"},
}

# Muesli itself writes folder_id only through a single-column UPDATE, so this
# write survives the app running. Waiting out its write lock is enough.
BUSY_TIMEOUT_SECONDS = 10

# Rule 2 files the meetings of one named person into Product Strategy. The name is
# set on this machine and never committed: MUESLI_STRATEGY_PERSON, or
# "strategy_person" in the git-ignored local-settings.json at the repository root.
# With neither set, rule 2 is off.
LOCAL_SETTINGS = Path(__file__).resolve().parent.parent / "local-settings.json"


def load_strategy_person() -> str:
    """Read the strategy person's name from the environment or local settings.

    Returns:
        The name in lower case, or an empty string when rule 2 is off.
    """
    name = os.environ.get("MUESLI_STRATEGY_PERSON", "")
    if not name and LOCAL_SETTINGS.is_file():
        try:
            name = json.loads(LOCAL_SETTINGS.read_text(encoding="utf-8")).get("strategy_person", "")
        except (OSError, ValueError, AttributeError):
            name = ""
    return str(name).strip().lower()


STRATEGY_PERSON = load_strategy_person()


class Meeting:
    """One meeting as the filing rules see it."""
    def __init__(self, meeting_id: int, title: str, folder_id: Optional[int], people: List[str]) -> None:
        """Hold one meeting's fields and its normalized title.

        Args:
            meeting_id: The meeting's id.
            title: The meeting's title.
            folder_id: The current folder, or None when unfiled.
            people: Normalized participant lines.
        """
        self.id = meeting_id
        self.title = title
        self.folder_id = folder_id
        self.people = people
        self.key = normalize(title)


def normalize(text: str) -> str:
    """Lower-case text, plain its quotes and dashes and collapse whitespace.

    Args:
        text: A title or a participant line.

    Returns:
        The text in the form the rules compare against.
    """
    text = text.lower().strip()
    for fancy, plain in (("’", "'"), ("–", "-"), ("—", "-")):
        text = text.replace(fancy, plain)
    return re.sub(r"\s+", " ", text)


def starts(*prefixes: str) -> Callable[[Meeting], bool]:
    """Build a rule that matches titles starting with any prefix.

    Args:
        *prefixes: Normalized title prefixes.

    Returns:
        A predicate over a Meeting.
    """
    return lambda m: m.key.startswith(prefixes)


def contains(*parts: str) -> Callable[[Meeting], bool]:
    """Build a rule that matches titles containing any part.

    Args:
        *parts: Normalized title fragments.

    Returns:
        A predicate over a Meeting.
    """
    return lambda m: any(part in m.key for part in parts)


def strategy_person_took_part(m: Meeting) -> bool:
    """Report whether the strategy person is on the participant list.

    Args:
        m: The meeting to check.

    Returns:
        True when rule 2 is on and a participant line names that person.
    """
    return bool(STRATEGY_PERSON) and any(STRATEGY_PERSON in person for person in m.people)


# Rule 2 and its ask case are handled in decide(), because a title that names
# the strategy person without that person taking part is the operator's call and stops the rules.
# Rule 11, "everything else to Random", is not applied: a one-off topic often
# belongs in Product Strategy or Design Check-in, which only a reading decides.
TITLE_RULES: List[Tuple[int, str, Callable[[Meeting], bool]]] = [
    (3, "D. Direction Switch", starts("daily - direction switch", "retro - direction switch team")),
    (4, "D. Side Quests", starts("daily - side quest team", "retro - side quest team")),
    (5, "D. Product", starts("daily - product")),
    (6, "D. Data & ML", lambda m: re.search(r"\bdaily\b|\bstand-?up\b", m.key) is not None),
    (7, "Product Strategy", lambda m: contains("product+tech strategy sync", "product prios weekly")(m)
        or m.key.startswith("wbr - engineering")),
    (8, "Design Check-in", lambda m: "branding + design" in m.key and "check-in" in m.key),
    (9, "Barter", lambda m: re.search(r"[\[{(]mandatory[\]})]", m.key) is not None
        or ("monthly" in m.key and ("wrap-up" in m.key or "snapshot" in m.key))),
    (10, "Kick-offs", lambda m: re.match(r"kick[ -]?off\b", m.key) is not None),
]

# ───────────────────────────────────────────────────────────────
# 2. GUARDS
# ───────────────────────────────────────────────────────────────


class HookError(Exception):
    """An error Muesli should record in meeting-hook.log."""


def read_event(raw: str) -> int:
    """Validate Muesli's hook event and return its meeting id.

    Args:
        raw: The text Muesli wrote to stdin.

    Returns:
        The positive meeting id.

    Raises:
        ValueError: When the event is not one this script understands.
    """
    try:
        event = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise ValueError(f"stdin is not JSON: {exc}") from exc
    if not isinstance(event, dict):
        raise ValueError("event is not a JSON object")
    if event.get("schemaVersion") != 1 or event.get("event") != "meeting.completed" or event.get("kind") != "meeting":
        raise ValueError(
            f"unsupported event: schemaVersion={event.get('schemaVersion')!r} event={event.get('event')!r}"
        )
    meeting_id = event.get("id")
    if not isinstance(meeting_id, int) or isinstance(meeting_id, bool) or meeting_id <= 0:
        raise ValueError(f"event id is not a positive integer: {meeting_id!r}")
    return meeting_id


def check_schema(db: sqlite3.Connection) -> None:
    """Stop when a column this hook reads or writes is missing.

    Args:
        db: An open connection to a Muesli library.

    Raises:
        HookError: When a required column is missing.
    """
    for table, needed in REQUIRED_COLUMNS.items():
        have = {row[1] for row in db.execute(f"PRAGMA table_info({table})")}
        missing = needed - have
        if missing:
            raise HookError(f"Muesli's database changed: {table} lacks {sorted(missing)}")


def folder_paths(db: sqlite3.Connection) -> Dict[int, str]:
    """Map folder id to its display path, such as 'Daily / Product'.

    Args:
        db: An open connection to a Muesli library.

    Returns:
        The full 'Parent / Child' path for every folder id.
    """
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


def resolve_leaf(paths: Dict[int, str], leaf: str) -> int:
    # By leaf name, so renaming a parent folder in the app does not break filing.
    """Find the one folder with a given leaf name.

    Args:
        paths: Folder id to display path, from folder_paths().
        leaf: The folder's own name, any case.

    Returns:
        The id of the matching folder.

    Raises:
        HookError: When no folder or several folders carry the name.
    """
    matches = [fid for fid, p in paths.items() if p.split(" / ")[-1].lower() == leaf.lower()]
    if len(matches) != 1:
        found = "no folder" if not matches else f"{len(matches)} folders"
        raise HookError(f"{found} named {leaf!r}; update the rules in filing.md and this hook")
    return matches[0]


# ───────────────────────────────────────────────────────────────
# 3. DECIDE AND FILE
# ───────────────────────────────────────────────────────────────


def load_meeting(db: sqlite3.Connection, meeting_id: int) -> Meeting:
    """Read one meeting and its visible participants.

    Args:
        db: An open connection to a Muesli library.
        meeting_id: The id from the hook event.

    Returns:
        The meeting with its normalized title and participant lines.

    Raises:
        HookError: When the meeting is missing or deleted.
    """
    row = db.execute(
        "SELECT id, title, folder_id FROM meetings WHERE id = ? AND deleted_at IS NULL", (meeting_id,)
    ).fetchone()
    if row is None:
        raise HookError(f"meeting {meeting_id} not found or deleted")
    people = [
        normalize(f"{name or ''} {email or ''}")
        for name, email in db.execute(
            "SELECT display_name, email_address FROM meeting_participants "
            "WHERE meeting_id = ? AND is_suppressed = 0",
            (meeting_id,),
        )
    ]
    return Meeting(row[0], row[1] or "", row[2], people)


def decide(m: Meeting) -> Tuple[str, Optional[int], Optional[str]]:
    """Return (outcome, rule number, folder leaf) for one meeting."""
    if m.folder_id is not None:
        return "already-filed", None, None
    if "communit" in m.key:
        return "file", 1, "Communities"
    if strategy_person_took_part(m):
        return "file", 2, "Product Strategy"
    if STRATEGY_PERSON and STRATEGY_PERSON in m.key:
        return "ask-operator", 2, None
    for number, leaf, matches in TITLE_RULES:
        if matches(m):
            return "file", number, leaf
    return "unmatched", None, None


def journal(path: Path, entry: dict) -> None:
    """Append one timestamped decision to the filing journal.

    Args:
        path: The journal file beside the library.
        entry: The decision to record.
    """
    entry = {"at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), **entry}
    with path.open("a", encoding="utf-8") as handle:
        handle.write(json.dumps(entry, ensure_ascii=False) + "\n")


def run(meeting_id: int, db_path: Path, dry_run: bool) -> None:
    """Decide where one meeting belongs and file it when a rule decides.

    Args:
        meeting_id: The id from the hook event.
        db_path: The library to change.
        dry_run: Decide and journal, but write nothing.

    Raises:
        HookError: When the library or the write does not match expectations.
    """
    if not db_path.exists():
        raise HookError(f"Muesli database not found at {db_path}")
    journal_path = db_path.parent / JOURNAL_NAME
    db = sqlite3.connect(db_path, timeout=BUSY_TIMEOUT_SECONDS)
    try:
        check_schema(db)
        meeting = load_meeting(db, meeting_id)
        outcome, rule, leaf = decide(meeting)
        entry = {"id": meeting.id, "title": meeting.title, "outcome": outcome, "rule": rule}
        if outcome != "file":
            journal(journal_path, entry)
            return
        paths = folder_paths(db)
        folder_id = resolve_leaf(paths, leaf)
        entry["folder"] = paths[folder_id]
        if dry_run:
            journal(journal_path, {**entry, "outcome": "dry-run"})
            return
        with db:
            changed = db.execute(
                "UPDATE meetings SET folder_id = ?, updated_at = strftime('%s','now'), sync_dirty = 1 "
                "WHERE id = ? AND folder_id IS NULL AND deleted_at IS NULL",
                (folder_id, meeting.id),
            ).rowcount
        after = db.execute("SELECT folder_id FROM meetings WHERE id = ?", (meeting.id,)).fetchone()
        if changed != 1 or after is None or after[0] != folder_id:
            journal(journal_path, {**entry, "outcome": "not-written"})
            raise HookError(f"meeting {meeting.id} was not filed; its folder is now {after[0] if after else None}")
        journal(journal_path, {**entry, "outcome": "filed", "rollback_folder_id": None})
    finally:
        db.close()


def start_export_move(meeting_id: int, db_path: Path, dry_run: bool) -> None:
    # Detached, because Muesli may write the export after this hook returns and
    # the hook must not hold Muesli for the minutes the export can take.
    """Start export_notes.py in the background to move this meeting's export into its folder.

    Args:
        meeting_id: The id from the hook event.
        db_path: The library the hook used.
        dry_run: Pass --dry-run on, so a test moves nothing.
    """
    command = [sys.executable, str(EXPORT_SCRIPT), "--wait-for", str(meeting_id)]
    if db_path != DB_PATH:
        # A test on a copy of the library must never move files in the live export folder.
        test_out = db_path.parent / "meeting-notes"
        test_out.mkdir(exist_ok=True)
        command += ["--db", str(db_path), "--out", str(test_out), "--timeout", "15"]
    if dry_run:
        command.append("--dry-run")
    with (db_path.parent / EXPORT_LOG_NAME).open("a", encoding="utf-8") as log:
        log.write(f"[{datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')}] meeting {meeting_id}\n")
        log.flush()
        subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)


def main() -> int:
    """Read the event from stdin and file its meeting.

    Returns:
        0 when filed or left unfiled on purpose, 1 on an error, 2 on an unknown event.
    """
    parser = argparse.ArgumentParser(description="File a finished Muesli meeting by the standing rules.")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--db")
    args = parser.parse_args()
    db_path = Path(args.db).expanduser().resolve() if args.db else DB_PATH
    try:
        meeting_id = read_event(sys.stdin.read())
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 2
    try:
        run(meeting_id, db_path, args.dry_run)
    except (HookError, sqlite3.Error, OSError) as exc:
        print(f"Error: meeting {meeting_id}: {exc}", file=sys.stderr)
        return 1
    else:
        # Start the move only after a filing that returned, so a failed filing leaves the export alone.
        try:
            start_export_move(meeting_id, db_path, args.dry_run)
        except OSError as exc:
            print(f"Error: meeting {meeting_id}: export move not started: {exc}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
