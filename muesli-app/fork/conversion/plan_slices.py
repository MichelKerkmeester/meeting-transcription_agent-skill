#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: PLAN SLICES
# ───────────────────────────────────────────────────────────────
r"""
Pack tracked files into line bounded work slices and check a plan.

Usage:
    python3 plan_slices.py list <root> <glob>...
    python3 plan_slices.py slices <file list> --max-lines <n> --executors <a,b,...> [--root <root>]
    python3 plan_slices.py verify <slices file> <file list>

Output:
    list    one in scope path per line, sorted
    slices  one row per slice: <id>\t<executor>\t<lines>\t<path> <path> ...
    verify  slices-ok when every listed file sits in exactly one slice, else
            one line per problem and exit 1. The executor and line columns
            are not checked

`slices` and `verify` exit 2 on a file list that holds no path.

Options:
    --max-lines   line budget of one slice
    --executors   comma separated executor names, assigned round robin
    --root        folder the listed paths are relative to, the current one by default

A glob follows fnmatch rules, except that `*`, `?` and `[...]` never match a
folder separator, so `src/*.py` matches `src/a.py` but not `src/nested/a.py`.
`**` alone matches across folders. `list` leaves out the paths named in
`exclusions.txt` next to this file.
"""

from __future__ import annotations

import argparse
import fnmatch
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Set, Tuple

EXCLUSIONS_NAME = "exclusions.txt"
APP_ROOTS = ("native", "scripts")


class PlanError(RuntimeError):
    """A failure the command line reports as a one line message."""


@dataclass(frozen=True)
class Slice:
    """One work slice: an id, an executor, a line total and the paths it holds."""

    identifier: str
    executor: str
    lines: int
    paths: Tuple[str, ...]


def exclusion_entries() -> List[str]:
    """
    Read the exclusion entries that sit next to this tool.

    Returns:
        Entries relative to the app tree, comments and blank lines dropped
    """
    path = Path(__file__).resolve().parent / EXCLUSIONS_NAME
    if not path.is_file():
        return []

    entries: List[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        entry = line.strip()
        if entry and not entry.startswith("#"):
            entries.append(entry)
    return entries


def app_suffix(path: str) -> str:
    """
    Cut a path down to the part that starts at an app root folder.

    Args:
        path: path as git reports it from the top of the work tree

    Returns:
        The suffix that starts at `native/` or `scripts/`, else the path itself
    """
    parts = path.split("/")
    for index, part in enumerate(parts):
        if part in APP_ROOTS:
            return "/".join(parts[index:])
    return path


def is_excluded(path: str, entries: Sequence[str]) -> bool:
    """
    Tell whether a path names an excluded file or lies in an excluded folder.

    Args:
        path: path as git reports it from the top of the work tree
        entries: exclusion entries, a trailing slash marks a folder

    Returns:
        True when the path is excluded
    """
    suffix = app_suffix(path)
    for entry in entries:
        if entry.endswith("/"):
            if suffix == entry.rstrip("/") or suffix.startswith(entry):
                return True
        elif suffix == entry:
            return True
    return False


def path_matches(path: str, pattern: str) -> bool:
    """
    Match a path against a glob one folder at a time.

    Args:
        path: path relative to the folder the tool was given
        pattern: glob whose wildcards stay inside one folder, but for `**`

    Returns:
        True when the whole path matches the whole pattern
    """
    return _match_parts(path.split("/"), pattern.split("/"))


def _match_parts(parts: Sequence[str], patterns: Sequence[str]) -> bool:
    if not patterns:
        return not parts

    head = patterns[0]
    if head == "**":
        return any(
            _match_parts(parts[start:], patterns[1:])
            for start in range(len(parts) + 1)
        )
    if not parts:
        return False
    return fnmatch.fnmatchcase(parts[0], head) and _match_parts(
        parts[1:], patterns[1:]
    )


def git_output(root: Path, arguments: Sequence[str]) -> str:
    """
    Run one read only git query in a folder and return what it prints.

    Args:
        root: folder that holds the repository
        arguments: git arguments that name the query

    Returns:
        The standard output of git

    Raises:
        PlanError: when git rejects the query
    """
    completed = subprocess.run(
        ["git", "-C", str(root), *arguments],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="surrogateescape",
        check=False,
    )
    if completed.returncode != 0:
        raise PlanError(
            completed.stderr.strip() or f"git {' '.join(arguments)} failed in {root}"
        )
    return completed.stdout


def tracked_files(root: Path) -> Tuple[str, List[str]]:
    """
    Ask git for the files tracked under a folder, named from the work tree top.

    Args:
        root: folder that holds the repository

    Returns:
        The prefix of `root` inside the work tree, empty at its top, and the
        paths relative to that top

    Raises:
        PlanError: when git cannot list the folder
    """
    prefix = git_output(root, ["rev-parse", "--show-prefix"]).strip()
    # A null separated listing keeps git from quoting unusual path names.
    listing = git_output(root, ["ls-files", "-z", "--full-name"])
    return prefix, [entry for entry in listing.split("\0") if entry]


def read_text_file(path: Path) -> str:
    """
    Read a text file, reporting a readable message when it cannot be read.

    Args:
        path: file to read

    Returns:
        The content of the file

    Raises:
        PlanError: when the file cannot be read or is not valid UTF-8
    """
    try:
        return path.read_text(encoding="utf-8")
    except OSError as error:
        raise PlanError(f"cannot read {path}") from error
    except UnicodeDecodeError as error:
        raise PlanError(f"cannot decode {path} as UTF-8") from error


def read_path_list(path: Path) -> List[str]:
    """
    Read a file list that holds one path per line.

    Args:
        path: file list

    Returns:
        The distinct paths in file order, blank lines dropped

    Raises:
        PlanError: when the file cannot be read, or a path holds a space or a tab
    """
    paths: List[str] = []
    seen: Set[str] = set()
    for line in read_text_file(path).splitlines():
        entry = line.strip()
        if not entry:
            continue
        if " " in entry or "\t" in entry:
            # A row separates its paths with spaces, so such a path cannot be
            # written down and read back.
            raise PlanError(f"path holds a space or a tab: {entry!r}")
        if entry not in seen:
            seen.add(entry)
            paths.append(entry)
    return paths


def require_paths(paths: List[str], source: str) -> List[str]:
    """
    Refuse a file list that holds no path, so an empty plan cannot pass.

    Args:
        paths: the paths read from a file list
        source: the file list, as it was named on the command line

    Returns:
        The paths, unchanged

    Raises:
        PlanError: when the list holds no path
    """
    if not paths:
        raise PlanError(f"file list is empty: {source}")
    return paths


def count_lines(path: Path) -> int:
    """
    Count the lines of a file without decoding it.

    Args:
        path: file to count

    Returns:
        The number of line breaks, plus one for an unterminated last line

    Raises:
        PlanError: when the file cannot be read
    """
    try:
        data = path.read_bytes()
    except OSError as error:
        raise PlanError(f"cannot read {path}") from error

    if not data:
        return 0
    breaks = data.count(b"\n")
    return breaks if data.endswith(b"\n") else breaks + 1


def build_slices(
    paths: Sequence[str],
    line_counts: Sequence[int],
    max_lines: int,
    executors: Sequence[str],
) -> List[Slice]:
    """
    Pack paths in list order into slices that stay within a line budget.

    Args:
        paths: paths in the order they must be packed
        line_counts: the line total of each path, in the same order
        max_lines: line budget of one slice
        executors: executor names, assigned round robin over the slices

    Returns:
        One slice per group, identifiers `s001` upward
    """
    slices: List[Slice] = []
    current: List[str] = []
    current_lines = 0

    for path, lines in zip(paths, line_counts):
        alone = lines > max_lines
        if current and (alone or current_lines + lines > max_lines):
            slices.append(_make_slice(slices, current, current_lines, executors))
            current = []
            current_lines = 0
        if alone:
            # A file above the budget cannot share a slice with any other file.
            slices.append(_make_slice(slices, [path], lines, executors))
            continue
        current.append(path)
        current_lines += lines

    if current:
        slices.append(_make_slice(slices, current, current_lines, executors))
    return slices


def _make_slice(
    existing: Sequence[Slice],
    paths: List[str],
    lines: int,
    executors: Sequence[str],
) -> Slice:
    number = len(existing) + 1
    return Slice(
        identifier=f"s{number:03d}",
        executor=executors[(number - 1) % len(executors)],
        lines=lines,
        paths=tuple(paths),
    )


def format_row(work: Slice) -> str:
    """
    Render a slice as one tab separated row.

    Args:
        work: the slice to render

    Returns:
        `<id>`, executor, line total and the space separated paths
    """
    paths = " ".join(work.paths)
    return f"{work.identifier}\t{work.executor}\t{work.lines}\t{paths}"


def parse_slice_rows(text: str) -> Tuple[List[List[str]], List[int]]:
    """
    Read the paths of each slice row.

    Args:
        text: content of a slices file

    Returns:
        The paths of every usable row, and the numbers of the rows this tool
        cannot read
    """
    rows: List[List[str]] = []
    broken: List[int] = []
    for number, line in enumerate(text.splitlines(), start=1):
        if not line.strip():
            continue
        fields = line.split("\t")
        if len(fields) < 4:
            broken.append(number)
            continue
        rows.append(fields[3].split())
    return rows, broken


def verify_plan(slices_text: str, listed: Sequence[str]) -> List[str]:
    """
    Collect every problem that keeps a plan from matching a file list.

    Args:
        slices_text: content of a slices file
        listed: paths that must each sit in exactly one slice

    Returns:
        One message per problem, empty when the plan is exact
    """
    rows, broken = parse_slice_rows(slices_text)

    counts: Dict[str, int] = {}
    order: List[str] = []
    for paths in rows:
        for path in paths:
            if path not in counts:
                order.append(path)
            counts[path] = counts.get(path, 0) + 1

    wanted = list(dict.fromkeys(listed))
    wanted_set = set(wanted)
    problems: List[str] = []
    for path in wanted:
        found = counts.get(path, 0)
        if found == 0:
            problems.append(f"missing {path}")
        elif found > 1:
            problems.append(f"duplicate {path}")
    for path in order:
        if path not in wanted_set:
            problems.append(f"unknown {path}")
    for number in broken:
        problems.append(f"bad-row {number}")
    return problems


def command_list(root_argument: str, patterns: Sequence[str]) -> int:
    root = Path(root_argument)
    try:
        prefix, tracked = tracked_files(root)
    except PlanError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    entries = exclusion_entries()
    selected: Set[str] = set()
    for path in tracked:
        if not path.startswith(prefix):
            continue
        relative = path[len(prefix):]
        if is_excluded(path, entries):
            continue
        if any(path_matches(relative, pattern) for pattern in patterns):
            selected.add(relative)
    for path in sorted(selected):
        print(path)
    return 0


def command_slices(
    file_list: str,
    max_lines: int,
    executors_argument: str,
    root_argument: str,
) -> int:
    if max_lines < 0:
        print("error: --max-lines must not be negative", file=sys.stderr)
        return 2

    executors = [name.strip() for name in executors_argument.split(",") if name.strip()]
    if not executors:
        print("error: --executors needs at least one name", file=sys.stderr)
        return 2

    try:
        paths = require_paths(read_path_list(Path(file_list)), file_list)
        root = Path(root_argument)
        line_counts = [count_lines(root / path) for path in paths]
    except PlanError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    for work in build_slices(paths, line_counts, max_lines, executors):
        print(format_row(work))
    return 0


def command_verify(slices_argument: str, file_list: str) -> int:
    try:
        slices_text = read_text_file(Path(slices_argument))
        listed = require_paths(read_path_list(Path(file_list)), file_list)
    except PlanError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    problems = verify_plan(slices_text, listed)
    if not problems:
        print("slices-ok")
        return 0
    for problem in problems:
        print(problem)
    return 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="plan_slices.py",
        description="Pack tracked files into line bounded work slices and check a plan.",
    )
    commands = parser.add_subparsers(dest="command", required=True)

    list_command = commands.add_parser("list", help="print the in scope tracked paths")
    list_command.add_argument("root", help="git folder the paths are relative to")
    list_command.add_argument(
        "globs", nargs="+", metavar="glob", help="pattern a path must match"
    )

    slices_command = commands.add_parser("slices", help="pack a file list into slices")
    slices_command.add_argument("file_list", help="file with one path per line")
    slices_command.add_argument(
        "--max-lines", type=int, required=True, metavar="<n>", dest="max_lines"
    )
    slices_command.add_argument(
        "--executors", required=True, metavar="<a,b,...>", help="comma separated names"
    )
    slices_command.add_argument(
        "--root", default=".", metavar="<root>", help="folder the paths are relative to"
    )

    verify_command = commands.add_parser(
        "verify", help="check a slices file against a file list"
    )
    verify_command.add_argument("slices_file", metavar="<slices>")
    verify_command.add_argument("file_list", metavar="<file list>")
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    """
    Run one subcommand.

    Args:
        argv: arguments without the program name, the process arguments by default

    Returns:
        The process exit code
    """
    arguments = build_parser().parse_args(argv)
    if arguments.command == "list":
        return command_list(arguments.root, arguments.globs)
    if arguments.command == "slices":
        return command_slices(
            arguments.file_list,
            arguments.max_lines,
            arguments.executors,
            arguments.root,
        )
    return command_verify(arguments.slices_file, arguments.file_list)


if __name__ == "__main__":
    raise SystemExit(main())
