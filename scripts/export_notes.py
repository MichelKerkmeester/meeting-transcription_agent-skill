#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI NOTES EXPORT INTO THE FOLDER TREE
# ───────────────────────────────────────────────────────────────

"""
Write each meeting's notes as Markdown into a tree under meeting-notes/ that
mirrors the folders in Muesli, in the same format as Muesli's own auto-export.
Muesli writes every new export flat into meeting-notes/; this script puts it in
its folder, and rewrites exports after the notes were edited.

Usage: export_notes.py (--all | --sweep | --wait-for ID) [--dry-run] [--timeout S] [--db PATH] [--out DIR]
Output: one line per file written, moved or left in place, then a summary line.

Options:
    --all         Write every meeting that has notes, then move or remove its older copies.
    --sweep       Move existing exports into their folders, without rewriting them.
    --wait-for    Wait for the export of meeting ID to appear, then sweep (the post-meeting hook).
    --timeout     Seconds --wait-for waits, 300 by default.
    --dry-run     Report what would change and write nothing.
    --db          Another muesli.db, for testing on a copy.
    --out         Another export folder, for testing.
"""

import argparse
import json
import re
import sqlite3
import sys
import time
import unicodedata
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Tuple

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

SUPPORT_DIR = Path.home() / "Library/Application Support/Muesli"
DB_PATH = SUPPORT_DIR / "muesli.db"
CONFIG_PATH = SUPPORT_DIR / "config.json"
REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = REPO_ROOT / "meeting-notes"
FOOTER_PATH = REPO_ROOT / "assets" / "export-footer.txt"

# Muesli's export footer: its logo as an inline PNG and a link, copied byte for byte.
FOOTER = FOOTER_PATH.read_text(encoding="utf-8")

HEADER_TITLE = re.compile(r"^# (.+)$")
HEADER_DATE = re.compile(r"^\*\*Date:\*\* (.+)$")


class Meeting:
    """One live meeting with notes, as the export needs it."""
    def __init__(self, row: tuple, folder: str) -> None:
        """Hold the fields the export header and path use.

        Args:
            row: (id, title, start_time, duration_seconds, word_count, template, notes).
            folder: The folder path such as 'Dailies/D. Product', or '' when unfiled.
        """
        self.id, self.title, start, self.duration, self.words, self.template, self.notes = row
        self.start = datetime.fromisoformat(start.replace("Z", "+00:00")).astimezone()
        self.folder = folder

    @property
    def date_line(self) -> str:
        """The header date, local time to the minute, as Muesli writes it."""
        return f"{self.start.day} {self.start.strftime('%b %Y')} at {self.start.strftime('%H:%M')}"

# ───────────────────────────────────────────────────────────────
# 2. FORMAT
# ───────────────────────────────────────────────────────────────


def slug(text: str) -> str:
    """Turn a title into Muesli's file-name form: lower case, words joined by hyphens.

    Args:
        text: The meeting title.

    Returns:
        The slug, 'meeting' when nothing is left.
    """
    plain = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "-", plain.lower()).strip("-") or "meeting"


def duration(seconds: Optional[float]) -> str:
    """Format a duration the way Muesli's header does: '1h 8m', '27m 6s', '15m', '2s'.

    Args:
        seconds: The meeting length.

    Returns:
        The formatted length.
    """
    total = int(seconds or 0)
    hours, rest = divmod(total, 3600)
    minutes, secs = divmod(rest, 60)
    if hours:
        return f"{hours}h {minutes}m" if minutes else f"{hours}h"
    if minutes:
        return f"{minutes}m {secs}s" if secs else f"{minutes}m"
    return f"{secs}s"


def render(m: Meeting) -> str:
    """Build the export text: header, notes and Muesli's footer.

    Args:
        m: The meeting.

    Returns:
        The file content, without a final newline, as Muesli writes it.
    """
    header = (
        f"# {m.title}\n\n**Date:** {m.date_line}\n**Duration:** {duration(m.duration)}\n"
        f"**Words:** {m.words}\n**Template:** {m.template or 'Auto'}\n"
    )
    return f"{header}\n---\n\n{m.notes.strip()}\n\n---\n\n{FOOTER}"


def read_header(path: Path) -> Optional[Tuple[str, str]]:
    """Read the title and date line of an export file.

    Args:
        path: An export file.

    Returns:
        (title, date line), or None when the file is not a Muesli export.
    """
    try:
        lines = path.read_text(encoding="utf-8").split("\n", 4)
    except (OSError, UnicodeDecodeError):
        return None
    if len(lines) < 4:
        return None
    title, date = HEADER_TITLE.match(lines[0]), HEADER_DATE.match(lines[2])
    return (title.group(1), date.group(1)) if title and date else None

# ───────────────────────────────────────────────────────────────
# 3. LIBRARY
# ───────────────────────────────────────────────────────────────


def export_folder() -> Path:
    """Return the folder Muesli auto-exports to, read from its one named setting.

    Returns:
        The configured export folder, or meeting-notes/ in this repository.
    """
    try:
        value = json.loads(CONFIG_PATH.read_text(encoding="utf-8")).get("auto_export_markdown_folder_path")
    except (OSError, ValueError):
        value = None
    return Path(value) if value else DEFAULT_OUT


def folder_paths(db: sqlite3.Connection) -> Dict[int, str]:
    """Map folder id to its path on disk, such as 'Dailies/D. Product'.

    Args:
        db: An open connection to a Muesli library.

    Returns:
        The path of every folder, with '/' inside a name replaced by '-'.
    """
    rows = db.execute("SELECT id, name, parent_id FROM meeting_folders").fetchall()
    by_id = {fid: (name, parent) for fid, name, parent in rows}
    paths: Dict[int, str] = {}
    for fid in by_id:
        parts, current, seen = [], fid, set()
        while current is not None and current in by_id and current not in seen:
            seen.add(current)
            name, current = by_id[current]
            part = name.replace("/", "-").strip()
            # A '.' or '..' part would climb out of the export folder.
            parts.append(part if part not in ("", ".", "..") else "Untitled")
        paths[fid] = "/".join(reversed(parts))
    return paths


def load_meetings(db_path: Path) -> List[Meeting]:
    """Read every live meeting whose notes have at least one section.

    Args:
        db_path: The Muesli library, opened read-only.

    Returns:
        The meetings, oldest first.
    """
    db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        paths = folder_paths(db)
        rows = db.execute(
            "SELECT id, title, start_time, duration_seconds, word_count, selected_template_name, "
            "formatted_notes, folder_id FROM meetings WHERE deleted_at IS NULL "
            "AND formatted_notes LIKE '%## %' ORDER BY julianday(start_time), id"
        ).fetchall()
    finally:
        db.close()
    return [Meeting(row[:7], paths.get(row[7], "") if row[7] is not None else "") for row in rows]


def targets(meetings: List[Meeting], out: Path) -> Dict[int, Path]:
    """Give every meeting one file path; a second meeting with the same name on the same day gets '-2'.

    Args:
        meetings: The meetings, oldest first.
        out: The export folder.

    Returns:
        Meeting id to its file path.
    """
    taken: Dict[Path, int] = {}
    result: Dict[int, Path] = {}
    for m in meetings:
        base = f"{m.start.strftime('%Y-%m-%d')}-{slug(m.title)}"
        folder = out / m.folder if m.folder else out
        path, n = folder / f"{base}-notes.md", 2
        while path in taken:
            path, n = folder / f"{base}-{n}-notes.md", n + 1
        taken[path] = m.id
        result[m.id] = path
    return result


def owner_index(meetings: List[Meeting]) -> Dict[Tuple[str, str], List[int]]:
    """Index meetings by (title, date line), the two facts an export header carries.

    Args:
        meetings: The meetings.

    Returns:
        (title, date line) to the ids that share it.
    """
    index: Dict[Tuple[str, str], List[int]] = {}
    for m in meetings:
        index.setdefault((m.title, m.date_line), []).append(m.id)
    return index

# ───────────────────────────────────────────────────────────────
# 4. ACTIONS
# ───────────────────────────────────────────────────────────────


def place(src: Path, dst: Path, dry_run: bool) -> str:
    """Move one export to its target, replacing an older copy there.

    Args:
        src: The file where it is now.
        dst: Where it belongs.
        dry_run: Report only.

    Returns:
        A one-line report.
    """
    if not dry_run:
        dst.parent.mkdir(parents=True, exist_ok=True)
        src.replace(dst)
    return f"moved   {src.name} -> {dst}"


def sweep(meetings: List[Meeting], out: Path, dry_run: bool) -> Tuple[List[str], int]:
    """Move every export whose header names one meeting into that meeting's path.

    Args:
        meetings: The library's meetings.
        out: The export folder.
        dry_run: Report only.

    Returns:
        (report lines, number of files that could not be placed).
    """
    paths, index = targets(meetings, out), owner_index(meetings)
    report, unplaced = [], 0
    for file in sorted(out.rglob("*.md")):
        header = read_header(file)
        if header is None:
            continue
        owners = index.get(header, [])
        if len(owners) != 1:
            report.append(f"left    {file.relative_to(out)}: {'no meeting' if not owners else 'several meetings'} match its header")
            unplaced += 1
            continue
        target = paths[owners[0]]
        if file != target:
            report.append(place(file, target, dry_run))
    return report, unplaced


def write_all(meetings: List[Meeting], out: Path, dry_run: bool) -> Tuple[List[str], int]:
    """Write every meeting's export at its path, then move or drop older copies.

    Args:
        meetings: The library's meetings.
        out: The export folder.
        dry_run: Report only.

    Returns:
        (report lines, number of files that could not be placed).
    """
    paths, report = targets(meetings, out), []
    written = set()
    for m in meetings:
        path, text = paths[m.id], render(m)
        current = path.read_text(encoding="utf-8") if path.exists() else None
        if current != text:
            if not dry_run:
                path.parent.mkdir(parents=True, exist_ok=True)
                tmp = path.with_suffix(".md.tmp")
                tmp.write_text(text, encoding="utf-8")
                tmp.replace(path)
            report.append(f"{'updated' if current is not None else 'wrote  '} {path.relative_to(out)}")
        written.add(path)
    index, unplaced = owner_index(meetings), 0
    for file in sorted(out.rglob("*.md")):
        if file in written:
            continue
        header = read_header(file)
        owners = index.get(header, []) if header else []
        if len(owners) == 1:
            if not dry_run:
                file.unlink()
            report.append(f"removed {file.relative_to(out)}: older copy of {paths[owners[0]].relative_to(out)}")
        elif header:
            report.append(f"left    {file.relative_to(out)}: {'no meeting' if not owners else 'several meetings'} match its header")
            unplaced += 1
    return report, unplaced


def wait_for(meeting_id: int, db_path: Path, out: Path, timeout: int, dry_run: bool) -> Tuple[List[str], int]:
    """Wait until the export of one meeting exists, then sweep the whole folder.

    Args:
        meeting_id: The meeting the post-meeting hook reported.
        db_path: The Muesli library.
        out: The export folder.
        timeout: Seconds to wait for the export.
        dry_run: Report only.

    Returns:
        (report lines, number of files that could not be placed).
    """
    deadline = time.monotonic() + timeout
    while True:
        meetings = load_meetings(db_path)
        mine = next((m for m in meetings if m.id == meeting_id), None)
        if mine is not None:
            key = (mine.title, mine.date_line)
            if any(read_header(f) == key for f in out.rglob("*.md")):
                return sweep(meetings, out, dry_run)
        if time.monotonic() >= deadline:
            report, unplaced = sweep(meetings, out, dry_run)
            return [f"waited  {timeout}s: no export of meeting {meeting_id} appeared", *report], unplaced
        time.sleep(5)

# ───────────────────────────────────────────────────────────────
# 5. ENTRY POINT
# ───────────────────────────────────────────────────────────────


def main() -> int:
    """Parse the options and run one action.

    Returns:
        0 when every export is in place, 1 when a file could not be placed or on an error.
    """
    parser = argparse.ArgumentParser(description="Export Muesli notes into a tree that mirrors its folders.")
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--all", action="store_true")
    action.add_argument("--sweep", action="store_true")
    action.add_argument("--wait-for", type=int, metavar="ID")
    parser.add_argument("--timeout", type=int, default=300)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--db")
    parser.add_argument("--out")
    args = parser.parse_args()
    db_path = Path(args.db).expanduser().resolve() if args.db else DB_PATH
    out = Path(args.out).expanduser().resolve() if args.out else export_folder()
    if not db_path.exists() or not out.is_dir():
        print(f"Error: missing {db_path if not db_path.exists() else out}", file=sys.stderr)
        return 1
    try:
        if args.all:
            report, unplaced = write_all(load_meetings(db_path), out, args.dry_run)
        elif args.sweep:
            report, unplaced = sweep(load_meetings(db_path), out, args.dry_run)
        else:
            report, unplaced = wait_for(args.wait_for, db_path, out, args.timeout, args.dry_run)
    except (sqlite3.Error, OSError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1
    for line in report:
        print(line)
    changes = sum(1 for line in report if line.split(" ", 1)[0] in ("wrote", "updated", "moved", "removed"))
    print(f"{'dry run: ' if args.dry_run else ''}{changes} changes, {unplaced} left in place")
    return 1 if unplaced else 0


if __name__ == "__main__":
    sys.exit(main())
