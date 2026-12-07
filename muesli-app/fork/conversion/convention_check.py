#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Convention Check
# ───────────────────────────────────────────────────────────────
"""Check source comments against the repository conventions.

Usage: python3 -I convention_check.py <root> [--scope <file list>] [--verbose]
Output: One count line per rule, then files and skipped counts, then violations.

Options:
    --scope     Read one path per line from the given file.
    --verbose   Print each finding as <path>:<line>: <rule>.
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Iterable, Sequence

RULE_SLASH = "// " + "\u2500" * 63
RULE_HASH = "# " + "\u2500" * 63
SOURCE_SUFFIXES = (".swift", ".m", ".h", ".c", ".sh", ".py")
SKIP_DIRS = frozenset({".git", ".build", "fork"})
DIRECTIVES = frozenset(
    {
        "swiftlint",
        "swift-tools-version",
        "sourcery",
        "swiftformat",
        "periphery",
        "nolint",
        "shellcheck",
        "pylint",
        "noqa",
        "pragma",
        "eslint",
    }
)
COLON_DIRECTIVES = frozenset({"type", "fmt"})
# A first word that names something in the file's own code keeps its spelling.
# The header tool holds the same three values and a test holds them equal.
CODE_LITERALS = frozenset({"nil", "true", "false", "self"})
CONTROL_WORDS = frozenset(
    {
        "any", "as", "async", "await", "case", "catch", "defer", "do", "else",
        "for", "get", "guard", "if", "in", "is", "repeat", "rethrows", "return",
        "set", "some", "switch", "throws", "try", "where", "while",
    }
)
CODE_NAME = re.compile(
    r"\b(?:func|class|struct|enum|protocol|typealias|actor|def)\s+([A-Za-z_]\w*)"
    r"|(?<![.\w])([A-Za-z_]\w*)(?:\(|\s*\{)"
)
RULE_ORDER = {
    "header-missing": 0,
    "comment-lowercase": 1,
    "comment-trailing": 2,
    "comment-issue-id": 3,
    "comment-history": 4,
}
ISSUE_RE = re.compile(r"(#\d{2,}|\bPR \d+|\bissue \d+)", re.IGNORECASE)
HISTORY_RE = re.compile(
    r"\b(used to|previously|no longer|was changed|legacy|originally)\b",
    re.IGNORECASE,
)
ENCODING_RE = re.compile(r"^[ \t\f]*#.*?coding[:=][ \t]*([-_.a-zA-Z0-9]+)")


@dataclass(frozen=True)
class Comment:
    """One comment fragment with the physical line it belongs to."""

    line: int
    text: str
    kind: str
    plain: bool = False
    trailing: bool = False


@dataclass
class FileReport:
    """Findings for one in-scope file."""

    path: str
    skipped: bool = False
    reason: str = ""
    findings: list[tuple[int, str]] = field(default_factory=list)
    history: list[tuple[int, str]] = field(default_factory=list)


class _CStyleScanner:
    """Small lexer for Swift, Objective-C and C comments and literals."""

    def __init__(self, text: str, swift: bool) -> None:
        self.text = text
        self.n = len(text)
        self.i = 0
        self.line = 1
        self.code = False
        self.comments: list[Comment] = []
        self.swift = swift

    def scan(self) -> list[Comment]:
        while self.i < self.n:
            char = self.text[self.i]
            if char == "\n":
                self.i += 1
                self.line += 1
                self.code = False
            elif char == "/" and self._peek(1) == "/":
                self._line_comment()
            elif char == "/" and self._peek(1) == "*":
                self._block_comment()
            elif char == '"':
                self.i = self._quoted(0, self.i)
                self.code = True
            elif char == "'" and not self.swift:
                self.i = self._char_literal(self.i)
                self.code = True
            elif char == "#" and self.swift:
                self._hash_token()
            else:
                if not char.isspace():
                    self.code = True
                self.i += 1
        return self.comments

    def _peek(self, offset: int) -> str:
        index = self.i + offset
        return self.text[index] if index < self.n else ""

    def _line_comment(self) -> None:
        end = self.text.find("\n", self.i)
        if end < 0:
            end = self.n
        raw = self.text[self.i + 2 : end].rstrip("\r")
        plain = not (
            raw.startswith("/")
            or raw.startswith("!")
            or raw.lstrip().startswith("MARK:")
        )
        self.comments.append(Comment(self.line, raw, "line", plain, self.code))
        self.i = end

    def _block_comment(self) -> None:
        start_line = self.line
        self.i += 2
        depth = 1
        segment_start = self.i
        segments: list[str] = []
        while self.i < self.n:
            char = self.text[self.i]
            nxt = self._peek(1)
            if char == "/" and nxt == "*":
                depth += 1
                self.i += 2
            elif char == "*" and nxt == "/":
                depth -= 1
                if depth == 0:
                    segments.append(self.text[segment_start : self.i])
                    self.i += 2
                    break
                self.i += 2
            elif char == "\n":
                segments.append(self.text[segment_start : self.i])
                self.i += 1
                self.line += 1
                self.code = False
                segment_start = self.i
            else:
                self.i += 1
        else:
            segments.append(self.text[segment_start :])
        for offset, segment in enumerate(segments):
            self.comments.append(
                Comment(start_line + offset, segment.rstrip("\r"), "block")
            )

    def _hash_token(self) -> None:
        index = self.i
        while index < self.n and self.text[index] == "#":
            index += 1
        hashes = index - self.i
        if index < self.n and self.text[index] == '"':
            self.i = self._quoted(hashes, index)
            self.code = True
            return
        if index < self.n and self.text[index] == "/":
            self.i = self._regex(hashes, index)
            self.code = True
            return
        self.i += 1
        self.code = True

    def _quoted(self, hashes: int, start: int) -> int:
        triple = self.text.startswith('"""', start)
        quote = '"""' if triple else '"'
        closing = quote + "#" * hashes
        index = start + len(quote)
        while index < self.n:
            if self.text.startswith(closing, index):
                return index + len(closing)
            char = self.text[index]
            if char == "\n":
                if not triple:
                    return index
                self.line += 1
                index += 1
                continue
            if char == "\\":
                index = self._escape(hashes, index)
                continue
            index += 1
        return self.n

    def _escape(self, hashes: int, index: int) -> int:
        cursor = index + 1
        seen = 0
        while seen < hashes and cursor < self.n and self.text[cursor] == "#":
            cursor += 1
            seen += 1
        if seen < hashes:
            return index + 1
        if cursor < self.n and self.text[cursor] == "(":
            return self._parens(cursor + 1)
        if cursor < self.n and self.text[cursor] == "\n":
            self.line += 1
        return cursor + 1

    def _parens(self, start: int) -> int:
        depth = 1
        index = start
        code = True
        while index < self.n:
            char = self.text[index]
            if char == "\n":
                self.line += 1
                index += 1
                code = False
            elif char == '"':
                index = self._quoted(0, index)
                code = True
            elif char == "#":
                cursor = index
                while cursor < self.n and self.text[cursor] == "#":
                    cursor += 1
                hashes = cursor - index
                if cursor < self.n and self.text[cursor] == '"':
                    index = self._quoted(hashes, cursor)
                elif cursor < self.n and self.text[cursor] == "/":
                    index = self._regex(hashes, cursor)
                else:
                    index += 1
                code = True
            elif char == "'" and not self.swift:
                index = self._char_literal(index)
                code = True
            elif char == "(":
                depth += 1
                index += 1
                code = True
            elif char == ")":
                depth -= 1
                if depth == 0:
                    return index + 1
                index += 1
                code = True
            elif char == "/" and index + 1 < self.n and self.text[index + 1] == "/":
                newline = self.text.find("\n", index)
                end = self.n if newline < 0 else newline
                raw = self.text[index + 2 : end].rstrip("\r")
                plain = not (
                    raw.startswith("/")
                    or raw.startswith("!")
                    or raw.lstrip().startswith("MARK:")
                )
                self.comments.append(Comment(self.line, raw, "line", plain, code))
                index = end
            elif char == "/" and index + 1 < self.n and self.text[index + 1] == "*":
                index = self._skip_raw_block(index)
            else:
                if not char.isspace():
                    code = True
                index += 1
        return index

    def _skip_raw_block(self, start: int) -> int:
        depth = 1
        index = start + 2
        while index < self.n:
            if self.text.startswith("/*", index):
                depth += 1
                index += 2
            elif self.text.startswith("*/", index):
                depth -= 1
                index += 2
                if depth == 0:
                    return index
            elif self.text[index] == "\n":
                self.line += 1
                index += 1
            else:
                index += 1
        return index

    def _regex(self, hashes: int, start: int) -> int:
        closing = "/" + "#" * hashes
        index = start + 1
        while index < self.n:
            char = self.text[index]
            if char == "\\":
                if index + 1 < self.n and self.text[index + 1] == "\n":
                    self.line += 1
                index += 2
                continue
            if self.text.startswith(closing, index):
                return index + len(closing)
            if char == "\n":
                self.line += 1
            index += 1
        return self.n

    def _char_literal(self, start: int) -> int:
        index = start + 1
        while index < self.n:
            char = self.text[index]
            if char == "\\":
                index += 2
                continue
            if char == "'":
                return index + 1
            if char == "\n":
                return index
            index += 1
        return self.n


def _python_quote(text: str, index: int) -> int | None:
    """Return the index of a Python string quote that starts at index."""
    char = text[index]
    if char in "'\"":
        return index
    if char in "rRbBuUfF" and (
        index == 0 or not (text[index - 1].isalnum() or text[index - 1] == "_")
    ):
        cursor = index
        while (
            cursor < len(text)
            and cursor - index < 2
            and text[cursor] in "rRbBuUfF"
        ):
            cursor += 1
        if cursor < len(text) and text[cursor] in "'\"":
            return cursor
    return None


def _scan_python_string(text: str, quote_index: int) -> tuple[int, int]:
    quote = text[quote_index]
    triple = text.startswith(quote * 3, quote_index)
    closing = quote * 3 if triple else quote
    index = quote_index + len(closing)
    newlines = 0
    while index < len(text):
        if text.startswith(closing, index):
            return index + len(closing), newlines
        char = text[index]
        if char == "\\":
            if index + 1 < len(text) and text[index + 1] == "\n":
                newlines += 1
                index += 2
                continue
            index += 2
            continue
        if char == "\n":
            if not triple:
                return index, newlines
            newlines += 1
            index += 1
            continue
        index += 1
    return len(text), newlines


def _tokenize_python(text: str) -> list[Comment]:
    comments: list[Comment] = []
    index = 0
    line = 1
    code = False
    while index < len(text):
        char = text[index]
        if char == "\n":
            index += 1
            line += 1
            code = False
            continue
        if char == "#":
            end = text.find("\n", index)
            if end < 0:
                end = len(text)
            raw = text[index + 1 : end].rstrip("\r")
            plain = not (line == 1 and raw.startswith("!"))
            comments.append(Comment(line, raw, "line", plain, code))
            index = end
            continue
        quote_index = _python_quote(text, index)
        if quote_index is not None:
            index, newlines = _scan_python_string(text, quote_index)
            line += newlines
            code = True
            continue
        if not char.isspace():
            code = True
        index += 1
    return comments


def _parse_heredoc(line: str, index: int) -> tuple[str, bool, int] | None:
    cursor = index + 2
    strip_tabs = False
    if cursor < len(line) and line[cursor] == "-":
        strip_tabs = True
        cursor += 1
    while cursor < len(line) and line[cursor] in " \t":
        cursor += 1
    if cursor >= len(line):
        return None
    if line[cursor] in "'\"":
        quote = line[cursor]
        cursor += 1
        start = cursor
        while cursor < len(line) and line[cursor] != quote:
            cursor += 1
        if cursor >= len(line):
            return None
        return line[start:cursor], strip_tabs, cursor + 1
    if line[cursor] == "\\":
        cursor += 1
    start = cursor
    while cursor < len(line) and line[cursor] not in " \t;|&<>()":
        cursor += 1
    if cursor == start:
        return None
    return line[start:cursor], strip_tabs, cursor


def _tokenize_shell(text: str) -> list[Comment]:
    comments: list[Comment] = []
    quote: str | None = None
    pending: list[tuple[str, bool]] = []
    for line_number, raw in enumerate(text.split("\n"), start=1):
        line = raw.rstrip("\r")
        if pending:
            delimiter, strip_tabs = pending[0]
            candidate = line.lstrip("\t") if strip_tabs else line
            if candidate == delimiter:
                pending.pop(0)
            continue
        index = 0
        code = False
        while index < len(line):
            char = line[index]
            if quote is not None:
                if char == "\\" and quote != "'":
                    index += 2
                    continue
                if char == quote:
                    quote = None
                index += 1
                continue
            if char == "\\":
                index += 2
                continue
            if char in "'\"`":
                quote = char
                code = True
                index += 1
                continue
            if char == "#" and (
                index == 0 or line[index - 1] in " \t;|&()<>"
            ):
                body = line[index + 1 :]
                plain = not (line_number == 1 and body.startswith("!"))
                comments.append(Comment(line_number, body, "line", plain, code))
                break
            if char == "<" and index + 1 < len(line) and line[index + 1] == "<":
                if index + 2 < len(line) and line[index + 2] == "<":
                    code = True
                    index += 3
                    continue
                parsed = _parse_heredoc(line, index)
                if parsed is not None:
                    delimiter, strip_tabs, end = parsed
                    pending.append((delimiter, strip_tabs))
                    code = True
                    index = end
                    continue
            if not char.isspace():
                code = True
            index += 1
    return comments


def tokenize(text: str, language: str) -> list[Comment]:
    """Return every comment fragment in text for the given language."""
    if language == "shell":
        return _tokenize_shell(text)
    if language == "python":
        return _tokenize_python(text)
    return _CStyleScanner(text, language == "swift").scan()


def language_for(path: Path) -> str | None:
    """Return the lexer name for a source suffix."""
    suffix = path.suffix.lower()
    if suffix == ".swift":
        return "swift"
    if suffix in {".m", ".h", ".c"}:
        return "c"
    if suffix == ".sh":
        return "shell"
    if suffix == ".py":
        return "python"
    return None


def _expected_header_start(
    language: str, filename: str, lines: Sequence[str]
) -> tuple[int, bool]:
    if language == "shell":
        return 1, bool(lines) and lines[0].startswith("#")
    if language == "python":
        index = 0
        if lines and lines[0].startswith("#!"):
            index = 1
        if index < len(lines) and ENCODING_RE.match(lines[index]):
            index += 1
        elif (
            index == 0
            and len(lines) > 1
            and lines[0].lstrip().startswith("#")
            and ENCODING_RE.match(lines[1])
        ):
            # An encoding line may stand on line 2 below a comment line.
            index = 2
        return index, True
    if filename == "Package.swift":
        ready = bool(lines) and lines[0].startswith("// swift-tools-version")
        return 1, ready
    return 0, True


def _header_ok(
    lines: Sequence[str], start: int, rule: str, prefix: str
) -> bool:
    if start + 2 >= len(lines):
        return False
    return (
        lines[start] == rule
        and lines[start + 1].startswith(prefix)
        and lines[start + 1][len(prefix) :].strip() != ""
        and lines[start + 2] == rule
    )


def _starts_with_directive(raw: str) -> bool:
    """Return True when the first word of a comment is a tool directive."""
    words = raw.split()
    if not words:
        return False
    first = words[0].lower()
    head, separator, _ = first.partition(":")
    return (
        first in DIRECTIVES
        or head in DIRECTIVES
        or (bool(separator) and head in COLON_DIRECTIVES)
    )


def _code_names(lines: Sequence[str], comments: Sequence[Comment]) -> frozenset[str]:
    """Return the functions and types the code declares, the names it calls
    without a receiver and the Swift literals.

    Each comment is cut from its line first, so a word in a comment never
    counts as a name.
    """
    code = list(lines)
    for comment in comments:
        index = comment.line - 1
        if 0 <= index < len(code) and comment.text:
            cut = code[index].rfind(comment.text)
            if cut >= 0:
                code[index] = code[index][:cut]
    names = {first or second for first, second in CODE_NAME.findall("\n".join(code))}
    return frozenset(names - CONTROL_WORDS) | CODE_LITERALS


def _lowercase_violation(
    raw: str, previous: str | None, code_names: frozenset[str] = frozenset()
) -> bool:
    stripped = raw.strip()
    if not stripped or not ("a" <= stripped[0] <= "z"):
        return False
    first = stripped.split()[0]
    if "[" in first or first.rstrip(",.;:!?") in code_names:
        return False
    if any(char.isdigit() or char in "_.(:=/" for char in first):
        return False
    if any("A" <= char <= "Z" for char in first[1:]):
        return False
    if first in {"http", "https"} or first.startswith("www."):
        return False
    if _starts_with_directive(stripped):
        return False
    if previous is not None and not previous.rstrip().endswith((".", "!", "?", ":")):
        return False
    return True


def _check_file(path: Path, display: str, language: str) -> FileReport:
    report = FileReport(display)
    text = path.read_text(encoding="utf-8", errors="replace")
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    lines = text.splitlines()
    start, ready = _expected_header_start(language, path.name, lines)
    if language == "shell":
        if not lines or not lines[0].startswith("#"):
            report.skipped = True
            report.reason = "line 1 is code"
            return report
    if language == "shell":
        rule, prefix = RULE_HASH, "# COMPONENT: "
    elif language == "python":
        rule, prefix = RULE_HASH, "# MODULE: "
    else:
        rule, prefix = RULE_SLASH, "// MODULE: "
    if not ready or not _header_ok(lines, start, rule, prefix):
        report.findings.append((start + 1, "header-missing"))
    # A shell file only ever gains inserted comment lines, so only its header is checked.
    if language == "shell":
        return report
    comments = tokenize(text, language)
    previous = {
        comment.line: comment.text
        for comment in comments
        if comment.kind == "line" and comment.plain and not comment.trailing
    }
    code_names = _code_names(lines, comments)
    for comment in comments:
        if comment.kind == "line" and comment.plain:
            if _lowercase_violation(
                comment.text, previous.get(comment.line - 1), code_names
            ):
                report.findings.append((comment.line, "comment-lowercase"))
            # A directive acts on the line it stands on, so it stays there.
            # A Python trailing comment is never moved, so it is not a violation.
            if (
                comment.trailing
                and language != "python"
                and not _starts_with_directive(comment.text)
            ):
                report.findings.append((comment.line, "comment-trailing"))
        if ISSUE_RE.search(comment.text):
            report.findings.append((comment.line, "comment-issue-id"))
        if HISTORY_RE.search(comment.text):
            report.history.append((comment.line, "comment-history"))
    return report


def load_exclusions(path: Path) -> list[str]:
    """Read the exclusion list, ignoring blank lines and hash comments."""
    if not path.is_file():
        return []
    entries: list[str] = []
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        entries.append(line)
    return entries


def _exclusion_keys(rel_path: str, root_name: str) -> list[str]:
    keys = [rel_path]
    parts = rel_path.split("/")
    for index, part in enumerate(parts):
        if part in {"native", "scripts"}:
            keys.append("/".join(parts[index:]))
    if root_name in {"native", "scripts"}:
        keys.append(root_name + "/" + rel_path)
    return keys


def is_excluded(
    rel_path: str, entries: Sequence[str], root_name: str = ""
) -> bool:
    """Return True when a relative path matches an exclusion entry."""
    for key in _exclusion_keys(rel_path, root_name):
        for entry in entries:
            base = entry.rstrip("/")
            if entry.endswith("/"):
                if key == base or key.startswith(base + "/"):
                    return True
            elif key == entry:
                return True
    return False


def _walk_source_paths(root: Path) -> Iterable[Path]:
    for directory, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(name for name in dirnames if name not in SKIP_DIRS)
        for filename in sorted(filenames):
            if filename.lower().endswith(SOURCE_SUFFIXES):
                yield Path(directory) / filename


def _scope_entries(scope_file: Path) -> list[str]:
    """Return the non-empty, trimmed scope lines in file order."""
    entries: list[str] = []
    for raw in scope_file.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if line:
            entries.append(line)
    return entries


def _scope_paths(
    root: Path, entries: Sequence[str]
) -> tuple[list[Path], list[str]]:
    """Return the scope files and the entries that name no file under the root."""
    paths: list[Path] = []
    missing: list[str] = []
    resolved_root = root.resolve()
    for entry in entries:
        candidate = Path(entry)
        if not candidate.is_absolute():
            candidate = root / candidate
        # Resolve before comparing so an entry cannot escape the root through "..".
        try:
            candidate.resolve().relative_to(resolved_root)
        except (OSError, ValueError):
            missing.append(entry)
            continue
        if candidate.is_file():
            paths.append(candidate)
        else:
            missing.append(entry)
    return paths, missing


def _display_path(path: Path, root: Path) -> str:
    try:
        relative = os.path.relpath(path, root)
    except ValueError:
        relative = str(path)
    return relative.replace(os.sep, "/")


def main(argv: Sequence[str] | None = None) -> int:
    """Run the checker and return the process exit code."""
    parser = argparse.ArgumentParser(
        description="Check source comments against the conventions."
    )
    parser.add_argument("root", help="folder to scan")
    parser.add_argument("--scope", help="file list with one path per line")
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="print each finding before the totals",
    )
    args = parser.parse_args(argv)
    root = Path(args.root)
    if not root.is_dir():
        print(f"error: not a folder: {root}", file=sys.stderr)
        return 1
    exclusions = load_exclusions(Path(__file__).resolve().with_name("exclusions.txt"))
    if args.scope:
        scope_file = Path(args.scope)
        if not scope_file.is_file():
            print(f"error: not a file: {scope_file}", file=sys.stderr)
            return 1
        entries = _scope_entries(scope_file)
        if not entries:
            print("convention_check.py: scope list is empty", file=sys.stderr)
            return 2
        paths, missing = _scope_paths(root, entries)
        if missing:
            for entry in missing:
                print(
                    f"convention_check.py: scope entry not found: {entry}",
                    file=sys.stderr,
                )
            return 2
    else:
        paths = list(_walk_source_paths(root))

    counts = {
        "header-missing": 0,
        "comment-lowercase": 0,
        "comment-trailing": 0,
        "comment-issue-id": 0,
        "comment-history": 0,
    }
    reports: list[FileReport] = []
    seen: set[str] = set()
    for path in paths:
        display = _display_path(path, root)
        if display in seen:
            continue
        seen.add(display)
        language = language_for(path)
        if language is None:
            continue
        if is_excluded(display, exclusions, root.name):
            reports.append(FileReport(display, skipped=True, reason="excluded"))
            continue
        reports.append(_check_file(path, display, language))

    for report in reports:
        if report.skipped:
            continue
        for _, rule in report.findings:
            counts[rule] += 1
        counts["comment-history"] += len(report.history)

    for report in reports:
        if report.skipped:
            print(f"skipped {report.path}: {report.reason}")
    if args.verbose:
        rows: list[tuple[str, int, str]] = []
        for report in reports:
            for line, rule in report.findings:
                rows.append((report.path, line, rule))
            for line, rule in report.history:
                rows.append((report.path, line, rule))
        rows.sort(key=lambda row: (row[0], row[1], RULE_ORDER[row[2]]))
        for path, line, rule in rows:
            print(f"{path}:{line}: {rule}")

    print(f"header-missing={counts['header-missing']}")
    print(f"comment-lowercase={counts['comment-lowercase']}")
    print(f"comment-trailing={counts['comment-trailing']}")
    print(f"comment-issue-id={counts['comment-issue-id']}")
    print(f"comment-history={counts['comment-history']} (advice)")
    skipped = sum(1 for report in reports if report.skipped)
    print(f"files={len(reports)} skipped={skipped}")
    violations = (
        counts["header-missing"]
        + counts["comment-lowercase"]
        + counts["comment-trailing"]
        + counts["comment-issue-id"]
    )
    print(f"violations={violations}")
    return 0 if violations == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
