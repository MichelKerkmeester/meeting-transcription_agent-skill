#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Check Playbook Scenarios
# ───────────────────────────────────────────────────────────────
"""Check a manual testing playbook against every feature catalog entry.

Usage: python3 -I check_playbook_scenarios.py --playbook <folder> --catalog <folder>
Output: Findings, followed by scenario, entry and violation counts.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Iterator, Optional, Sequence


_ROOT_NAME = "manual-testing-playbook.md"
_SECTION_HEADINGS = (
    ("## 1. OVERVIEW", ("## 1. OVERVIEW",)),
    ("## 2. SCENARIO CONTRACT", ("## 2. SCENARIO CONTRACT",)),
    ("## 3. TEST EXECUTION", ("## 3. TEST EXECUTION",)),
    ("## 4. SOURCE FILES", ("## 4. SOURCE FILES", "## 4. REFERENCES")),
    ("## 5. SOURCE METADATA", ("## 5. SOURCE METADATA",)),
)
_LIST_FIELDS = ("Feature ID", "Feature Name", "Scenario Objective", "Exact Prompt")
_HEADING_FIELDS = (
    "Exact Command Sequence",
    "Expected Signals",
    "Evidence",
    "Pass/Fail Criteria",
    "Failure Triage",
)
_ALLOWED_NEEDS = frozenset(
    (
        "recording",
        "calendar-event",
        "network-backend",
        "api-key",
        "model-download",
        "permission",
        "none",
    )
)
_BANNED_WORDS = ("sqlite3", "muesli.db", "config.json", "Application Support")
_ID_RE = re.compile(r"MUE-[0-9]{3}")
_STEP_RE = re.compile(r"^\s*\d+\. ")
_UNDO_RE = re.compile(r"^(?:- )?Undo: \S")
_HEADING_RE = re.compile(r"^(#{1,6})(?!#)\s*(.*)$")
_LINK_RE = re.compile(r"(?<!!)\[[^\]]*\]\((<[^>]*>|[^)\s]+)(?:\s+[^)]*)?\)")
_EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
_KEY_PATTERNS = (
    (re.compile(r"sk-[A-Za-z0-9_-]{20,}"), True),
    (re.compile(r"AIza[A-Za-z0-9_-]{20,}"), False),
    (re.compile(r"ghp_[A-Za-z0-9]{20,}"), False),
    (re.compile(r"xox[bpa]-[A-Za-z0-9-]{10,}"), False),
    (re.compile(r"Bearer [A-Za-z0-9._-]{20,}"), False),
)
_HOME_RE = re.compile(r"/(?:Users|home)/[^\s]+")
_SCHEME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*:")


def _read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def _headings(lines: Sequence[str]) -> list[tuple[int, int, str]]:
    headings: list[tuple[int, int, str]] = []
    in_fence = False
    for index, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        match = _HEADING_RE.match(stripped)
        if match:
            headings.append((index, len(match.group(1)), stripped))
    return headings


def _section_positions(
    headings: Sequence[tuple[int, int, str]],
) -> list[Optional[int]]:
    return [
        next(
            (
                index
                for index, _level, text in headings
                if text in variants
            ),
            None,
        )
        for _detail, variants in _SECTION_HEADINGS
    ]


def _section_two_bounds(
    headings: Sequence[tuple[int, int, str]],
    line_count: int,
) -> Optional[tuple[int, int]]:
    start = next(
        (
            index
            for index, _level, text in headings
            if text == "## 2. SCENARIO CONTRACT"
        ),
        None,
    )
    if start is None:
        return None
    end = line_count
    for index, level, _text in headings:
        if index > start and level <= 2:
            end = index
            break
    return start, end


def _block_end(
    headings: Sequence[tuple[int, int, str]],
    heading_index: int,
    limit: int,
) -> int:
    for index, level, _text in headings:
        if index > heading_index and level <= 3:
            return min(index, limit)
    return limit


def _feature_id(lines: Sequence[str]) -> Optional[str]:
    prefix = "- Feature ID:"
    for line in lines:
        if not line.startswith(prefix):
            continue
        value = line[len(prefix) :].strip()
        if len(value) >= 2 and value.startswith("`") and value.endswith("`"):
            value = value[1:-1].strip()
        if _ID_RE.fullmatch(value):
            return value
    return None


def _frontmatter_title(lines: Sequence[str]) -> Optional[str]:
    if not lines or lines[0].strip() != "---":
        return None
    for line in lines[1:]:
        stripped = line.strip()
        if stripped == "---":
            break
        if not stripped.startswith("title:"):
            continue
        value = stripped[len("title:") :].strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
            value = value[1:-1]
        return value
    return None


def _link_targets(lines: Sequence[str]) -> Iterator[str]:
    in_fence = False
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        for match in _LINK_RE.finditer(line):
            target = match.group(1)
            if target.startswith("<") and target.endswith(">"):
                target = target[1:-1]
            yield target


def _has_fail_when(line: str) -> bool:
    marker = "FAIL when "
    start = line.find(marker)
    while start >= 0:
        if line[start + len(marker) :].strip():
            return True
        start = line.find(marker, start + 1)
    return False


def _scenario_findings(
    label: str,
    lines: Sequence[str],
) -> tuple[list[tuple[int, str]], Optional[str]]:
    findings: list[tuple[int, str]] = []
    headings = _headings(lines)
    positions = _section_positions(headings)
    for (detail, _variants), position in zip(_SECTION_HEADINGS, positions):
        if position is None:
            findings.append((3, f"{detail}: missing section"))
    if all(position is not None for position in positions):
        present = [position for position in positions if position is not None]
        if any(present[index] >= present[index + 1] for index in range(len(present) - 1)):
            findings.append((4, "section order"))

    bounds = _section_two_bounds(headings, len(lines))
    section_lines = lines[bounds[0] + 1 : bounds[1]] if bounds else []
    section_headings = (
        [
            heading
            for heading in headings
            if bounds[0] < heading[0] < bounds[1]
        ]
        if bounds
        else []
    )

    needs_lines = [
        line.strip()
        for line in section_lines
        if line.strip().startswith("Needs:")
    ]
    if not needs_lines:
        findings.append((5, "missing need"))
    seen_needs: set[str] = set()
    for needs_line in needs_lines:
        values = [
            value.strip()
            for value in needs_line[len("Needs:") :].split(",")
        ]
        has_other = any(value != "none" for value in values)
        for value in values:
            if value == "":
                detail = ""
            elif value == "none":
                if not has_other:
                    continue
                detail = "none"
            elif value in _ALLOWED_NEEDS:
                continue
            else:
                detail = value
            if detail in seen_needs:
                continue
            seen_needs.add(detail)
            findings.append((6, f"{detail}: unknown need"))

    def has_bullet_after(index: int) -> bool:
        position = index + 1
        while position < len(section_lines) and not section_lines[position].strip():
            position += 1
        return (
            position < len(section_lines)
            and section_lines[position].startswith("- ")
        )

    precondition_indexes = [
        index
        for index, line in enumerate(section_lines)
        if line.strip() == "Preconditions:"
    ]
    if not any(has_bullet_after(index) for index in precondition_indexes):
        findings.append((7, "missing preconditions"))

    for field in _LIST_FIELDS:
        prefix = f"- {field}:"
        field_lines = [line for line in section_lines if line.startswith(prefix)]
        if not field_lines:
            findings.append((8, f"{field}: missing field"))
        elif not any(line[len(prefix) :].strip() for line in field_lines):
            findings.append((9, f"{field}: empty field"))

    blocks: dict[str, Optional[list[str]]] = {}
    for field in _HEADING_FIELDS:
        heading_text = f"### {field}"
        heading_index = next(
            (
                index
                for index, level, text in section_headings
                if level == 3 and text == heading_text
            ),
            None,
        )
        if heading_index is None:
            findings.append((8, f"{field}: missing field"))
            blocks[field] = None
            continue
        limit = bounds[1] if bounds else len(lines)
        end = _block_end(section_headings, heading_index, limit)
        block = list(lines[heading_index + 1 : end])
        blocks[field] = block
        if not any(line.strip() for line in block):
            findings.append((9, f"{field}: empty field"))

    command_block = blocks["Exact Command Sequence"]
    if command_block is not None and not any(
        _STEP_RE.match(line) for line in command_block
    ):
        findings.append((10, "no numbered step"))

    criteria_block = blocks["Pass/Fail Criteria"]
    if criteria_block is not None and not any(
        _has_fail_when(line) for line in criteria_block
    ):
        findings.append((11, "no FAIL when sentence"))

    feature_id = _feature_id(lines)
    title = _frontmatter_title(lines)
    if feature_id is None or title is None or not title.startswith(feature_id):
        findings.append((12, "missing id"))

    if f"../../feature-catalog/{label}" not in set(_link_targets(lines)):
        findings.append((15, "missing catalog link"))

    # A runner changes real data, so every scenario must say how to put it back.
    execution = positions[2]
    if execution is not None:
        end = next((index for index, level, _text in headings if index > execution and level <= 2), len(lines))
        if not any(_UNDO_RE.match(line) for line in lines[execution + 1 : end]):
            findings.append((16, "missing undo line"))

    return findings, feature_id


def _link_findings(path: Path, lines: Sequence[str]) -> list[tuple[int, str]]:
    broken: list[str] = []
    for target in _link_targets(lines):
        if target.startswith(("http:", "https:", "mailto:", "#")):
            continue
        relative = target.split("#", 1)[0]
        if not relative or relative.startswith("/") or _SCHEME_RE.match(relative):
            continue
        try:
            exists = (path.parent / relative).exists()
        except (OSError, ValueError):
            exists = False
        if not exists and target not in broken:
            broken.append(target)
    return [(16, f"{target}: broken link") for target in broken]


def _content_findings(lines: Sequence[str]) -> list[tuple[int, str]]:
    findings: list[tuple[int, str]] = []
    for line in lines:
        for _match in _EMAIL_RE.finditer(line):
            findings.append((17, "email: private pattern"))
        for pattern, needs_digit in _KEY_PATTERNS:
            for match in pattern.finditer(line):
                if needs_digit and not any(
                    character.isdigit() for character in match.group(0)
                ):
                    continue
                findings.append((17, "key: private pattern"))
        for _match in _HOME_RE.finditer(line):
            findings.append((17, "home path: private pattern"))

    lowered = [line.lower() for line in lines]
    for word in _BANNED_WORDS:
        needle = word.lower()
        if any(needle in line for line in lowered):
            findings.append((18, f"{word}: banned word"))

    if any("@@" in line for line in lines):
        findings.append((19, "leftover placeholder"))
    return findings


def _category_files(folder: Path) -> list[tuple[str, Path]]:
    # Scenarios and catalog entries share one layout: <folder>/<category>/<name>.md.
    files = [
        (path.relative_to(folder).as_posix(), path)
        for path in folder.glob("*/*.md")
        if path.is_file()
    ]
    return sorted(files, key=lambda item: item[0])


def _markdown_files(playbook: Path) -> list[tuple[str, Path]]:
    files: list[tuple[str, Path]] = []
    try:
        paths = sorted(playbook.rglob("*.md"), key=lambda path: path.as_posix())
    except OSError:
        return files
    for path in paths:
        if path.is_file():
            files.append((path.relative_to(playbook).as_posix(), path))
    return sorted(files, key=lambda item: item[0])


def main(argv: Optional[Sequence[str]] = None) -> int:
    """Run the checker and return its process exit code."""
    parser = argparse.ArgumentParser(
        description="Check manual testing playbook scenarios."
    )
    parser.add_argument("--playbook", required=True, help="playbook folder")
    parser.add_argument("--catalog", required=True, help="feature catalog folder")
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return int(exc.code) if isinstance(exc.code, int) else 1

    playbook = Path(args.playbook)
    catalog = Path(args.catalog)
    if not playbook.is_dir():
        print(f"error: not a folder: {playbook}", file=sys.stderr)
        return 2
    if not catalog.is_dir():
        print(f"error: not a folder: {catalog}", file=sys.stderr)
        return 2

    scenarios = _category_files(playbook)
    entries = _category_files(catalog)
    scenario_labels = {label for label, _path in scenarios}
    entry_labels = {label for label, _path in entries}

    records: list[tuple[str, int, int, str]] = []

    def add(label: str, check: int, message: str) -> None:
        records.append((label, check, len(records), f"{label}: {message}"))

    for label, _path in entries:
        if label not in scenario_labels:
            add(label, 1, "no scenario")
    for label, _path in scenarios:
        if label not in entry_labels:
            add(label, 2, "no catalog entry")

    scenario_ids: dict[str, str] = {}
    for label, path in scenarios:
        lines = _read_text(path).splitlines()
        findings, feature_id = _scenario_findings(label, lines)
        if feature_id is not None:
            scenario_ids[label] = feature_id
        for check, message in findings:
            add(label, check, message)

    by_id: dict[str, list[str]] = {}
    for label, feature_id in scenario_ids.items():
        by_id.setdefault(feature_id, []).append(label)
    for feature_id, labels in by_id.items():
        if len(labels) > 1:
            for label in labels:
                add(label, 13, f"{feature_id}: duplicate id")

    used_numbers = {int(feature_id[4:]) for feature_id in by_id}
    if used_numbers:
        highest = max(used_numbers)
        for number in range(1, highest + 1):
            if number not in used_numbers:
                add("playbook", 14, f"MUE-{number:03d}: id gap")

    root_file = playbook / _ROOT_NAME
    for label, path in _markdown_files(playbook):
        lines = _read_text(path).splitlines()
        for check, message in _content_findings(lines):
            add(label, check, message)
        if path == root_file or label in scenario_labels:
            for check, message in _link_findings(path, lines):
                add(label, check, message)

    records.sort(key=lambda record: (record[0], record[1], record[2]))
    for _label, _check, _order, line in records:
        print(line)
    print(f"scenarios={len(scenarios)} entries={len(entries)} violations={len(records)}")
    return 1 if records else 0


if __name__ == "__main__":
    sys.exit(main())
