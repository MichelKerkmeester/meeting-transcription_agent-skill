#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI FOLDER MOVE
# ───────────────────────────────────────────────────────────────

"""
Move meetings into a Muesli folder. muesli-cli has no folder command, so
this is the one guarded write path for filing.

Usage: python3 -I move_meetings.py --to "Folder" [--dry-run] [--db PATH] ID [ID ...]
       python3 -I move_meetings.py --to "Parent / Child" ID [ID ...]
Output: one line per meeting, old folder -> new folder; exit 0 on success,
        1 when nothing was written (Muesli running, unknown folder or id).

Options:
    --to        Target folder name, or a "Parent / Child" path when names repeat.
    --dry-run   Show what would move; write nothing and skip the backup.
    --db        Another muesli.db, for testing on a copy. The backup lands beside it.
"""

import argparse
import sqlite3
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from typing import Dict, List

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

SUPPORT_DIR = Path.home() / "Library/Application Support/Muesli"
DB_PATH = SUPPORT_DIR / "muesli.db"

# Columns this script writes or reads. A Muesli update that renames one should
# stop the script, not silently write the wrong field.
REQUIRED_COLUMNS = {
    "meetings": {"id", "title", "folder_id", "updated_at", "sync_dirty", "deleted_at"},
    "meeting_folders": {"id", "name", "parent_id"},
}

# ───────────────────────────────────────────────────────────────
# 2. GUARDS
# ───────────────────────────────────────────────────────────────


def fail(message: str) -> None:
    """Print an error to stderr and exit 1.

    Args:
        message: What went wrong, shown after 'Error: '.
    """
    print(f"Error: {message}", file=sys.stderr)
    sys.exit(1)


def muesli_running() -> bool:
    # The app keeps meetings in memory and writes them back, so a change made
    # under a running app can be overwritten.
    """Report whether the Muesli app is running.

    Returns:
        True when pgrep finds a process named Muesli.
    """
    return subprocess.run(["pgrep", "-x", "Muesli"], capture_output=True).returncode == 0


def check_schema(db: sqlite3.Connection) -> None:
    """Stop when a column this script reads or writes is missing.

    Args:
        db: An open connection to a Muesli library.
    """
    for table, needed in REQUIRED_COLUMNS.items():
        have = {row[1] for row in db.execute(f"PRAGMA table_info({table})")}
        missing = needed - have
        if missing:
            fail(f"Muesli's database changed: {table} lacks {sorted(missing)}. Re-read the schema before writing.")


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


def resolve_folder(paths: Dict[int, str], target: str) -> int:
    """Find the one folder a --to value names, or exit 1.

    Args:
        paths: Folder id to display path, from folder_paths().
        target: A folder name or a 'Parent / Child' path, any case.

    Returns:
        The id of the matching folder.
    """
    wanted = target.strip().lower()
    exact = [fid for fid, p in paths.items() if p.lower() == wanted]
    if len(exact) == 1:
        return exact[0]
    by_name = [fid for fid, p in paths.items() if p.lower().split(" / ")[-1] == wanted]
    if len(by_name) == 1:
        return by_name[0]
    if len(by_name) > 1:
        fail(f"{target!r} matches several folders: {[paths[f] for f in by_name]}. Use the 'Parent / Child' path.")
    fail(f"no folder named {target!r}. Folders: {sorted(paths.values())}. Create it in Muesli first.")
    return -1


# ───────────────────────────────────────────────────────────────
# 3. MOVE
# ───────────────────────────────────────────────────────────────


def backup(db: sqlite3.Connection, db_path: Path) -> Path:
    """Copy the library beside itself before a write.

    Args:
        db: The open connection to copy from.
        db_path: The library file, whose folder receives the copy.

    Returns:
        The path of the dated backup file.
    """
    stamp = datetime.now().strftime("%Y-%m-%d-%H%M%S")
    target = db_path.parent / f"muesli-backup-{stamp}-before-move.db"
    dest = sqlite3.connect(target)
    with dest:
        db.backup(dest)
    dest.close()
    return target


def move(target: str, ids: List[int], dry_run: bool, db_path: Path) -> None:
    """Move meetings into one folder, then read the change back.

    Args:
        target: The --to folder name or path.
        ids: Meeting ids, sorted and without repeats.
        dry_run: Print the plan and write nothing.
        db_path: The library to change.
    """
    if not db_path.exists():
        fail(f"Muesli database not found at {db_path}")
    if not dry_run and db_path.resolve() == DB_PATH.resolve() and muesli_running():
        fail("Muesli is running. Quit it first: osascript -e 'tell application \"Muesli\" to quit'")
    db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True) if dry_run else sqlite3.connect(db_path)
    check_schema(db)
    paths = folder_paths(db)
    folder_id = resolve_folder(paths, target)

    marks = ",".join("?" * len(ids))
    rows = db.execute(
        f"SELECT id, title, folder_id FROM meetings WHERE deleted_at IS NULL AND id IN ({marks})", ids
    ).fetchall()
    unknown = sorted(set(ids) - {r[0] for r in rows})
    if unknown:
        fail(f"unknown or deleted meeting ids: {unknown}. Nothing was moved.")

    for mid, title, old in rows:
        print(f"{mid:5d}  {paths.get(old, '(no folder)')} -> {paths[folder_id]}  {title}")
    if dry_run:
        print("Dry run: nothing written.")
        return

    saved = backup(db, db_path)
    with db:
        changed = db.execute(
            f"UPDATE meetings SET folder_id = ?, updated_at = strftime('%s','now'), sync_dirty = 1 "
            f"WHERE deleted_at IS NULL AND id IN ({marks})",
            [folder_id, *ids],
        ).rowcount
    after = dict(db.execute(f"SELECT id, folder_id FROM meetings WHERE id IN ({marks})", ids).fetchall())
    db.close()
    wrong = [mid for mid in ids if after.get(mid) != folder_id]
    print(f"Updated {changed} of {len(ids)}. Backup: {saved}")
    if changed != len(ids) or wrong:
        fail(f"read-back does not match the request (not in target: {wrong}); restore the backup above, "
             "removing muesli.db-wal and muesli.db-shm beside it.")


def main() -> int:
    """Parse the command line and run the move.

    Returns:
        0, since every failure exits through fail().
    """
    parser = argparse.ArgumentParser(description="Move Muesli meetings into a folder, safely.")
    parser.add_argument("--to", required=True, help='Folder name or "Parent / Child" path')
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--db")
    parser.add_argument("ids", nargs="+", type=int)
    args = parser.parse_args()
    move(args.to, sorted(set(args.ids)), args.dry_run, Path(args.db).expanduser().resolve() if args.db else DB_PATH)
    return 0


if __name__ == "__main__":
    sys.exit(main())
