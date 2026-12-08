#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Check Catalog Anchors
# ───────────────────────────────────────────────────────────────
"""Check feature catalog anchors against app source files.

Usage: python3 -I check_catalog_anchors.py --catalog <folder> --root <folder> [--inventory <tsv>] [--features <tsv>]
Output: Findings, followed by entry, anchor and violation counts.
"""
from __future__ import annotations

import argparse
import csv
import re
import sys
from pathlib import Path
from typing import Optional, Sequence


_ANCHOR_RE = re.compile(r"^line ([0-9]+): ([A-Za-z_][A-Za-z0-9_]*)")
_SEGMENT_RE = re.compile(r"^[a-z0-9-]+$")
_UPSTREAM_RE = re.compile(r"^upstream$")
_FEATURE_ORIGIN_RE = re.compile(r"^fork-(?:added|changed) \(([a-z0-9-]+)\)$")
_SEPARATOR_CELL_RE = re.compile(r"^:?-+:?$")
_LINK_RE = re.compile(r"(?<!!)\[[^\]]*\]\((<[^>]*>|[^)\s]+)(?:\s+[^)]*)?\)")


def _read_text(path: Path, replace_errors: bool = True) -> str:
    errors = "replace" if replace_errors else "strict"
    return path.read_text(encoding="utf-8", errors=errors)


def _table_cells(line: str) -> list[str]:
    cells = line.split("|")
    if line.startswith("|"):
        cells = cells[1:]
    if line.endswith("|"):
        cells = cells[:-1]
    return [cell.strip() for cell in cells]


def _is_separator(line: str) -> bool:
    cells = _table_cells(line)
    return bool(cells) and all(_SEPARATOR_CELL_RE.fullmatch(cell) for cell in cells)


def _table_rows(
    lines: Sequence[str],
    heading: str,
    header: Sequence[str],
) -> list[tuple[str, Optional[tuple[int, str]]]]:
    heading_index = next(
        (
            index
            for index, line in enumerate(lines)
            if line.strip() == heading
        ),
        None,
    )
    if heading_index is None:
        return []
    section_end = next(
        (
            index
            for index in range(heading_index + 1, len(lines))
            if lines[index].startswith("#")
        ),
        len(lines),
    )
    table_index: Optional[int] = None
    for index in range(heading_index + 1, section_end - 1):
        if lines[index].startswith("|") and lines[index + 1].startswith("|"):
            if _is_separator(lines[index + 1]):
                table_index = index
                break
    if table_index is None or _table_cells(lines[table_index]) != list(header):
        return []

    rows: list[tuple[str, Optional[tuple[int, str]]]] = []
    for line in lines[table_index + 2 : section_end]:
        if not line.startswith("|"):
            break
        cells = _table_cells(line)
        path = cells[0] if cells else ""
        if len(path) >= 2 and path.startswith("`") and path.endswith("`"):
            path = path[1:-1]
        role = cells[2].strip() if len(cells) >= 3 else ""
        match = _ANCHOR_RE.match(role)
        anchor = (int(match.group(1)), match.group(2)) if match else None
        rows.append((path, anchor))
    return rows


def _implementation_rows(
    lines: Sequence[str],
) -> list[tuple[str, Optional[tuple[int, str]]]]:
    return _table_rows(lines, "### Implementation", ("File", "Layer", "Role"))


def _test_files(lines: Sequence[str]) -> list[str]:
    # A test row needs no anchor, but its file must exist like any other.
    rows = _table_rows(lines, "### Validation And Tests", ("File", "Type", "Role"))
    return [path for path, _ in rows]


def _origin_lines(lines: Sequence[str]) -> list[str]:
    values: list[str] = []
    for line in lines:
        value = line
        if value.startswith("- ") or value.startswith("* "):
            value = value[2:]
        if value.startswith("Origin:"):
            values.append(value[len("Origin:") :].strip())
    return values


def _feature_origin(value: str) -> Optional[str]:
    match = _FEATURE_ORIGIN_RE.fullmatch(value)
    return match.group(1) if match else None


def _source_path(root: Path, root_resolved: Path, value: str) -> Optional[Path]:
    relative = Path(value)
    if relative.is_absolute():
        return None
    candidate = root / relative
    try:
        candidate.resolve().relative_to(root_resolved)
    except (OSError, RuntimeError, ValueError):
        return None
    return candidate if candidate.is_file() else None


def _has_symbol(line: str, symbol: str) -> bool:
    start = 0
    while True:
        index = line.find(symbol, start)
        if index < 0:
            return False
        before = line[index - 1] if index else ""
        end = index + len(symbol)
        after = line[end] if end < len(line) else ""
        if not (before.isalnum() or before == "_") and not (
            after.isalnum() or after == "_"
        ):
            return True
        start = index + 1


def _link_target(match: re.Match[str]) -> str:
    target = match.group(1)
    if target.startswith("<") and target.endswith(">"):
        return target[1:-1]
    return target


# A root section ends at the next heading of its own level or above. The H4 lines of a
# feature section belong to it, since the link to the entry stands under one of them.
_SECTION_END_RE = re.compile(r"#{1,3}(?!#)")


def _root_labels(text: Optional[str]) -> set[str]:
    if text is None:
        return set()
    lines = text.splitlines()
    labels: set[str] = set()
    for index, line in enumerate(lines):
        if not line.startswith("### "):
            continue
        end = next(
            (
                position
                for position in range(index + 1, len(lines))
                if _SECTION_END_RE.match(lines[position])
            ),
            len(lines),
        )
        for section_line in lines[index:end]:
            labels.update(_link_target(match) for match in _LINK_RE.finditer(section_line))
    return labels


_ENTRY_LINK_RE = re.compile(r"[^/]+/[^/]+\.md")


def _dangling_root_links(text: Optional[str], entry_labels: set[str]) -> list[str]:
    # Every link of the root file that has the shape of an entry label must name an entry.
    if text is None:
        return []
    dangling: list[str] = []
    for line in text.splitlines():
        for match in _LINK_RE.finditer(line):
            target = _link_target(match)
            if not _ENTRY_LINK_RE.fullmatch(target) or target.startswith("."):
                continue
            if target not in entry_labels and target not in dangling:
                dangling.append(target)
    return dangling


def _inventory(path: Path) -> tuple[list[str], set[str]]:
    text = _read_text(path, replace_errors=False)
    rows = list(csv.reader(text.splitlines(), delimiter="\t"))
    if not rows:
        raise ValueError("missing header")
    header = rows[0]
    if "category" not in header or "name" not in header:
        raise ValueError("missing columns")
    category_index = header.index("category")
    name_index = header.index("name")
    keys: list[str] = []
    for row in rows[1:]:
        if not row:
            continue
        category = row[category_index] if category_index < len(row) else ""
        name = row[name_index] if name_index < len(row) else ""
        keys.append(f"{category}/{name}.md")
    return keys, set(keys)


def _features(path: Path) -> tuple[list[tuple[str, str]], set[str]]:
    text = _read_text(path, replace_errors=False)
    rows = list(csv.reader(text.splitlines(), delimiter="\t"))
    feature_rows: list[tuple[str, str]] = []
    names: set[str] = set()
    for row in rows[1:]:
        if len(row) < 3:
            continue
        name, kind = row[0], row[2]
        # An origin line may name a row of kind feature only.
        if kind == "feature":
            names.add(name)
        feature_rows.append((name, kind))
    return feature_rows, names


def _entries(catalog: Path) -> list[tuple[str, Path]]:
    entries: list[tuple[str, Path]] = []
    try:
        categories = sorted(catalog.iterdir(), key=lambda path: path.name)
    except OSError:
        return entries
    for category in categories:
        if not category.is_dir():
            continue
        try:
            files = sorted(category.iterdir(), key=lambda path: path.name)
        except OSError:
            continue
        for path in files:
            if path.is_file() and path.name.endswith(".md"):
                entries.append((f"{category.name}/{path.name}", path))
    return sorted(entries, key=lambda entry: entry[0])


def _entry_findings(
    label: str,
    path: Path,
    root: Path,
    root_resolved: Path,
    root_labels: set[str],
    inventory_keys: Optional[set[str]],
    feature_names: Optional[set[str]],
) -> tuple[list[str], int, list[str]]:
    try:
        text = _read_text(path)
    except OSError:
        text = ""
    lines = text.splitlines()
    rows = _implementation_rows(lines)
    anchors = sum(anchor is not None for _, anchor in rows)
    findings: list[str] = []
    if anchors == 0:
        findings.append(f"{label}: no anchored row")

    bad_files: list[str] = []
    checked: list[tuple[str, tuple[int, str], Optional[list[str]]]] = []
    source_cache: dict[str, Optional[list[str]]] = {}
    for file_value, anchor in rows:
        source_path = _source_path(root, root_resolved, file_value)
        if source_path is None:
            bad_files.append(f"{label}: not a file: {file_value}")
            if anchor is not None:
                checked.append((file_value, anchor, None))
            continue
        if file_value not in source_cache:
            source_cache[file_value] = _read_text(source_path).splitlines()
        if anchor is not None:
            checked.append((file_value, anchor, source_cache[file_value]))
    for file_value in _test_files(lines):
        if _source_path(root, root_resolved, file_value) is None:
            bad_files.append(f"{label}: not a file: {file_value}")
    findings.extend(bad_files)

    out_of_range: list[str] = []
    off_line: list[str] = []
    for file_value, (number, symbol), source_lines in checked:
        if source_lines is None:
            continue
        if number == 0 or number > len(source_lines):
            out_of_range.append(f"{label}: line out of range: {file_value}:{number}")
        elif not _has_symbol(source_lines[number - 1], symbol):
            off_line.append(
                f"{label}: symbol not on line: {file_value}:{number} {symbol}"
            )
    findings.extend(out_of_range)
    findings.extend(off_line)

    origins = _origin_lines(lines)
    origin_features = [
        feature
        for value in origins
        if (feature := _feature_origin(value)) is not None
    ]
    if not origins:
        findings.append(f"{label}: no origin line")
    elif len(origins) > 1 or (
        not _UPSTREAM_RE.fullmatch(origins[0]) and not _feature_origin(origins[0])
    ):
        findings.append(f"{label}: malformed origin line")

    category, filename = label.split("/", 1)
    name = filename[:-3]
    for segment in (category, name):
        if not _SEGMENT_RE.fullmatch(segment):
            findings.append(f"{label}: bad path segment: {segment}")
    if label not in root_labels:
        findings.append(f"{label}: no H3 in root file")
    if inventory_keys is not None and label not in inventory_keys:
        findings.append(f"{label}: no inventory row")
    if feature_names is not None:
        for feature in origin_features:
            if feature not in feature_names:
                findings.append(f"{label}: unknown fork feature: {feature}")
    return findings, anchors, origin_features


def main(argv: Optional[Sequence[str]] = None) -> int:
    """Run the checker and return its process exit code."""
    parser = argparse.ArgumentParser(description="Check feature catalog anchors.")
    parser.add_argument("--catalog", required=True, help="feature catalog folder")
    parser.add_argument("--root", required=True, help="app source folder")
    parser.add_argument("--inventory", help="optional inventory TSV file")
    parser.add_argument("--features", help="optional features TSV file")
    try:
        args = parser.parse_args(argv)
    except SystemExit as exc:
        return int(exc.code) if isinstance(exc.code, int) else 1

    catalog = Path(args.catalog)
    root = Path(args.root)
    if not catalog.is_dir():
        print(f"error: not a folder: {catalog}", file=sys.stderr)
        return 2
    if not root.is_dir():
        print(f"error: not a folder: {root}", file=sys.stderr)
        return 2

    inventory_keys: Optional[set[str]] = None
    inventory_rows: list[str] = []
    if args.inventory is not None:
        inventory_path = Path(args.inventory)
        try:
            inventory_rows, inventory_keys = _inventory(inventory_path)
        except (OSError, UnicodeError):
            print(f"error: cannot read inventory: {inventory_path}", file=sys.stderr)
            return 2
        except ValueError:
            print(
                f"error: inventory must have columns category and name: {inventory_path}",
                file=sys.stderr,
            )
            return 2

    feature_rows: Optional[list[tuple[str, str]]] = None
    feature_names: Optional[set[str]] = None
    if args.features is not None:
        features_path = Path(args.features)
        try:
            feature_rows, feature_names = _features(features_path)
        except (OSError, UnicodeError):
            print(f"error: cannot read features: {features_path}", file=sys.stderr)
            return 2

    entries = _entries(catalog)
    root_file = catalog / "feature-catalog.md"
    try:
        root_text = _read_text(root_file)
    except OSError:
        root_text = None
    root_labels = _root_labels(root_text)
    root_resolved = root.resolve()

    findings: list[str] = []
    anchors = 0
    named_features: set[str] = set()
    for label, path in entries:
        entry_findings, entry_anchors, origin_features = _entry_findings(
            label,
            path,
            root,
            root_resolved,
            root_labels,
            inventory_keys,
            feature_names,
        )
        findings.extend(entry_findings)
        anchors += entry_anchors
        named_features.update(origin_features)

    entry_labels = {label for label, _ in entries}
    findings.extend(
        f"feature-catalog.md: link to no entry: {target}"
        for target in _dangling_root_links(root_text, entry_labels)
    )
    if inventory_keys is not None:
        findings.extend(
            f"{key}: no entry"
            for key in sorted(inventory_rows)
            if key not in entry_labels
        )
    if feature_rows is not None:
        features_basename = Path(args.features).name
        findings.extend(
            f"{features_basename}: fork feature not named: {name}"
            for name, kind in feature_rows
            if kind == "feature" and name not in named_features
        )

    for finding in findings:
        print(finding)
    print(f"entries={len(entries)} anchors={anchors} violations={len(findings)}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
