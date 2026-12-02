#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI VOCABULARY HELPER
# ───────────────────────────────────────────────────────────────

"""
Read-only helper for the custom vocabulary: export it without any key, and
count where its misheard forms still appear in meetings.

Usage: python3 -I vocabulary.py export --output PATH [--config PATH]
       python3 -I vocabulary.py scan [--from YYYY-MM-DD] [--to YYYY-MM-DD]
           [--term TEXT ...] [--format markdown|json] [--config PATH] [--db PATH]
Output: export writes PATH and prints the entry count; scan prints per-term
        counts; exit 0, 1 on bad input, 2 when config.json has no custom_words.

Subcommands:
    export  Write the portable dictionary muesli-cli transcribe --dictionary takes:
            a JSON array of {word, replacement, matching_threshold}. config.json
            also holds API keys, so pass this file to the CLI, never config.json.
    scan    Count each entry's misheard form (an entry with a replacement) in the
            stored transcripts and summaries of the chosen meetings. --term adds a
            candidate spelling to count, such as a name Muesli may be mishearing.
"""

import argparse
import json
import re
import sqlite3
import sys
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

SUPPORT_DIR = Path.home() / "Library/Application Support/Muesli"
CONFIG_PATH = SUPPORT_DIR / "config.json"
DB_PATH = SUPPORT_DIR / "muesli.db"

# The only fields copied out of config.json. Everything else in that file,
# including the API keys, stays where it is.
DICTIONARY_FIELDS = ("word", "replacement", "matching_threshold")

# ───────────────────────────────────────────────────────────────
# 2. DATA ACCESS
# ───────────────────────────────────────────────────────────────


def load_custom_words(path: Path) -> List[dict]:
    """Return the custom words as dictionary entries, reading no other key."""
    if not path.exists():
        print(f"Error: config.json not found at {path}", file=sys.stderr)
        raise SystemExit(1)
    words = json.loads(path.read_text(encoding="utf-8")).get("custom_words")
    if not isinstance(words, list):
        print("Error: config.json has no custom_words list; Muesli may have renamed it", file=sys.stderr)
        raise SystemExit(2)
    entries = []
    for item in words:
        if isinstance(item, dict) and item.get("word"):
            entries.append({field: item[field] for field in DICTIONARY_FIELDS if item.get(field) is not None})
    return entries


def connect_read_only(path: Path) -> sqlite3.Connection:
    """Open the library read-only, so a running Muesli is never disturbed."""
    if not path.exists():
        print(f"Error: Muesli database not found at {path}", file=sys.stderr)
        raise SystemExit(1)
    return sqlite3.connect(f"file:{path}?mode=ro", uri=True)


def parse_day(value: Optional[str], name: str) -> Optional[date]:
    """Parse an inclusive local calendar date, or exit 1 on a bad value."""
    if value is None:
        return None
    try:
        return date.fromisoformat(value)
    except ValueError:
        print(f"Error: {name} must be YYYY-MM-DD, got {value!r}", file=sys.stderr)
        raise SystemExit(1)


# ───────────────────────────────────────────────────────────────
# 3. COMMANDS
# ───────────────────────────────────────────────────────────────


def export(args: argparse.Namespace) -> int:
    """Write the key-free dictionary file and print how many entries it holds."""
    entries = load_custom_words(Path(args.config))
    output = Path(args.output)
    # Muesli's own folder holds config.json and muesli.db, and a stray --output
    # there would replace the settings or the library with this short list.
    if output.expanduser().resolve().is_relative_to(SUPPORT_DIR.resolve()):
        print(f"Error: --output must be outside {SUPPORT_DIR}, such as $TMPDIR/muesli-dictionary.json", file=sys.stderr)
        raise SystemExit(1)
    output.write_text(json.dumps(entries, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    output.chmod(0o600)
    print(f"wrote {len(entries)} entries to {output}")
    return 0


def scan(args: argparse.Namespace) -> int:
    """Count misheard forms per meeting in transcripts and summaries."""
    day_from, day_to = parse_day(args.date_from, "--from"), parse_day(args.date_to, "--to")
    if day_from and day_to and day_from > day_to:
        # A reversed range scans nothing, and "0 terms found" would read as a clean library.
        print(f"Error: --from {day_from} is after --to {day_to}", file=sys.stderr)
        raise SystemExit(1)
    terms: Dict[str, Optional[str]] = {
        entry["word"]: entry["replacement"]
        for entry in load_custom_words(Path(args.config)) if entry.get("replacement")
    }
    for term in args.term or []:
        terms.setdefault(term, None)
    patterns = {term: re.compile(rf"\b{re.escape(term)}\b", re.IGNORECASE) for term in terms}

    db = connect_read_only(Path(args.db))
    rows = db.execute(
        "SELECT id, title, start_time, raw_transcript, formatted_notes FROM meetings "
        "WHERE deleted_at IS NULL ORDER BY julianday(start_time), id"
    ).fetchall()

    results = {term: {"replacement": terms[term], "transcript": 0, "notes": 0, "meetings": []} for term in terms}
    scanned = 0
    for mid, title, start_time, transcript, notes in rows:
        local = datetime.strptime(start_time, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc).astimezone().date()
        if (day_from and local < day_from) or (day_to and local > day_to):
            continue
        scanned += 1
        for term, pattern in patterns.items():
            # A match already spelled exactly as the replacement is correct text,
            # which matters for entries that only fix casing, such as muesli. The
            # comparison stays case-sensitive: folding case would also drop the
            # lowercase mishearing those entries exist to catch.
            correct = terms[term]
            in_transcript = sum(1 for hit in pattern.findall(transcript or "") if hit != correct)
            in_notes = sum(1 for hit in pattern.findall(notes or "") if hit != correct)
            if in_transcript or in_notes:
                results[term]["transcript"] += in_transcript
                results[term]["notes"] += in_notes
                results[term]["meetings"].append(
                    {"id": mid, "title": title, "transcript": in_transcript, "notes": in_notes}
                )

    found = {term: data for term, data in results.items() if data["meetings"]}
    if args.format == "json":
        print(json.dumps({"meetings_scanned": scanned, "terms": found}, ensure_ascii=False, indent=1))
        return 0
    print(f"Scanned {scanned} meetings; {len(found)} of {len(terms)} terms found.\n")
    if found:
        print("| Term | Should be | In transcripts | In summaries | Meetings |")
        print("|---|---|---|---|---|")
        for term, data in sorted(found.items(), key=lambda item: -item[1]["transcript"]):
            ids = ", ".join(str(m["id"]) for m in data["meetings"])
            shown = data["replacement"] or "(candidate)"
            print(f"| {term} | {shown} | {data['transcript']} | {data['notes']} | {ids} |")
    return 0


# ───────────────────────────────────────────────────────────────
# 4. ENTRY POINT
# ───────────────────────────────────────────────────────────────


def main() -> int:
    """Parse the command line and run the chosen subcommand.

    Returns:
        The subcommand's exit code.
    """
    parser = argparse.ArgumentParser(description="Read-only helper for Muesli's custom vocabulary.")
    sub = parser.add_subparsers(dest="command", required=True)

    p_export = sub.add_parser("export", help="Write the key-free dictionary for transcribe --dictionary.")
    p_export.add_argument("--output", required=True, help="Path to write, such as $TMPDIR/muesli-dictionary.json")
    p_export.add_argument("--config", default=str(CONFIG_PATH))
    p_export.set_defaults(handler=export)

    p_scan = sub.add_parser("scan", help="Count misheard forms in stored transcripts and summaries.")
    p_scan.add_argument("--from", dest="date_from")
    p_scan.add_argument("--to", dest="date_to")
    p_scan.add_argument("--term", action="append", help="A candidate spelling to count; repeatable.")
    p_scan.add_argument("--format", choices=["markdown", "json"], default="markdown")
    p_scan.add_argument("--config", default=str(CONFIG_PATH))
    p_scan.add_argument("--db", default=str(DB_PATH))
    p_scan.set_defaults(handler=scan)

    args = parser.parse_args()
    return args.handler(args)


if __name__ == "__main__":
    sys.exit(main())
