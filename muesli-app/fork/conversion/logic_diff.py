#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: LOGIC DIFF
# ───────────────────────────────────────────────────────────────
"""Compare source files while ignoring changes that do not alter logic.

Usage: python3 -I logic_diff.py --repo <folder> --base <rev> (--head <rev> | --worktree)
       python3 -I logic_diff.py --old-dir <folder> --new-dir <folder>
Output: one line per file whose logic differs. Repository mode ends with
    `logic_changes=<n> files_checked=<m>`. Folder mode prints the paths alone
    and ends with `delta=same files=<n>` or `delta=changed` under --expect.
    A file that cannot be scanned counts as a logic change, with the reason
    on stderr. Exit 2 is kept for an input that cannot be read.
"""

from __future__ import annotations

import argparse
import functools
import ast
import json
import os
import re
import subprocess
import sys
from collections import Counter
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Iterable, Sequence


CODE_SUFFIXES = {".swift", ".m", ".h", ".c", ".py", ".sh"}
OPERATOR_CHARS = set("!%&*+-./:<=>?^|~")
SHELL_OPERATORS = ("<<<", "<<-", "&&", "||", ">>", "<<", ">&", "<&", ">|", ";;")
NUMBER_PATTERN = re.compile(
    r"(?:0[xX][0-9A-Fa-f_]+(?:\.[0-9A-Fa-f_]*)?(?:[pP][+-]?[0-9_]+)?"
    r"|0[bB][01_]+|0[oO][0-7_]+"
    r"|[0-9][0-9_]*(?:\.[0-9][0-9_]*)(?:[eE][+-]?[0-9_]+)?"
    r"|[0-9][0-9_]*(?:[eE][+-]?[0-9_]+)?)"
)


# A slash after one of these words starts an expression, so it may open a bare
# regex literal.
REGEX_PREFIX_KEYWORDS = frozenset(
    {"return", "case", "in", "where", "is", "as", "try", "await", "throw", "else"}
)


class DiffError(Exception):
    """An input cannot be compared using the contract's rules."""


@dataclass(frozen=True)
class SwiftToken:
    kind: str
    text: str
    line_break: bool = False
    trivia: bool = False


def _skip_block_comment(text: str, start: int) -> int:
    depth = 1
    index = start + 2
    while index < len(text) and depth:
        if text.startswith("/*", index):
            depth += 1
            index += 2
        elif text.startswith("*/", index):
            depth -= 1
            index += 2
        else:
            index += 1
    if depth:
        raise DiffError("unterminated block comment")
    return index


def _skip_c_block_comment(text: str, start: int) -> int:
    end = text.find("*/", start + 2)
    if end < 0:
        raise DiffError("unterminated block comment")
    return end + 2


def _string_open(text: str, start: int) -> tuple[int, str] | None:
    index = start
    while index < len(text) and text[index] == "#":
        index += 1
    if index >= len(text) or text[index] != '"':
        return None
    hashes = index - start
    delimiter = '"""' if text.startswith('"""', index) else '"'
    return hashes, delimiter


def _scan_interpolation(text: str, start: int) -> int:
    depth = 1
    index = start
    while index < len(text):
        if text.startswith("//", index):
            newline = text.find("\n", index + 2)
            index = len(text) if newline < 0 else newline + 1
            continue
        if text.startswith("/*", index):
            index = _skip_block_comment(text, index)
            continue
        if text.startswith("#/", index):
            index = _scan_regex(text, index)
            continue
        opening = _string_open(text, index)
        if opening is not None:
            index = _scan_string_correct(text, index, opening)
            continue
        char = text[index]
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                return index + 1
        index += 1
    raise DiffError("unterminated string interpolation")


def _scan_regex(text: str, start: int) -> int:
    index = start + 2
    while index < len(text):
        if text[index] == "\\":
            index += 2
        elif text.startswith("/#", index):
            return index + 2
        else:
            index += 1
    raise DiffError("unterminated extended regex literal")


def _bare_regex_end(source: str, start: int, tokens: Sequence[SwiftToken]) -> int | None:
    """Find the end of a span that Swift may read as a bare regex literal.

    Args:
        source: Source text to scan.
        start: Offset of a slash that opens no comment.
        tokens: Tokens found in front of the slash.

    Returns:
        The offset past the closing slash, or None when the slash is an operator.
        The answer leans toward a literal: a span kept as one token is compared
        byte for byte, which can only make the comparison stricter.
    """
    opener = source[start + 1:start + 2]
    if not opener or opener in " \t\r\n":
        return None
    if tokens:
        previous = tokens[-1]
        if previous.kind in {"number", "string", "regex"}:
            return None
        if previous.kind == "word" and previous.text not in REGEX_PREFIX_KEYWORDS:
            return None
        if previous.kind == "punctuation" and previous.text in ")]}":
            return None
    index = start + 1
    while index < len(source) and source[index] not in "\r\n":
        if source[index] == "\\":
            index += 2
            continue
        if source[index] == "/":
            return None if source[index - 1] in " \t" else index + 1
        index += 1
    return None


def swift_tokens(source: str, *, c_mode: bool = False) -> tuple[SwiftToken, ...]:
    """Return Swift-like lexical tokens with comments removed.

    Args:
        source: Source text to scan.

    Returns:
        Tokens that preserve literal bytes. Whitespace and comments are not
        tokens, but each token records whether any stood in front of it and
        whether that gap held a line break, because Swift reads `a +b` and
        `a + b` differently.
    """
    tokens: list[SwiftToken] = []
    index = 0
    pending_trivia = False
    pending_line_break = False

    def add(kind: str, end: int) -> None:
        nonlocal pending_trivia, pending_line_break
        tokens.append(SwiftToken(
            kind,
            source[index:end],
            pending_line_break if tokens else False,
            pending_trivia if tokens else False,
        ))
        pending_trivia = False
        pending_line_break = False

    while index < len(source):
        if source[index].isspace():
            pending_trivia = True
            pending_line_break |= source[index] in "\r\n"
            index += 1
            continue
        if source.startswith("//", index):
            pending_trivia = True
            cursor = index + 2
            while cursor < len(source):
                if c_mode and source.startswith("\\\r\n", cursor):
                    pending_line_break = True
                    cursor += 3
                    continue
                if c_mode and source.startswith("\\\n", cursor):
                    pending_line_break = True
                    cursor += 2
                    continue
                if source[cursor] in "\r\n":
                    pending_line_break = True
                    if source.startswith("\r\n", cursor):
                        cursor += 2
                    else:
                        cursor += 1
                    break
                cursor += 1
            index = cursor
            continue
        if source.startswith("/*", index):
            end = _skip_c_block_comment(source, index) if c_mode else _skip_block_comment(source, index)
            pending_trivia = True
            pending_line_break |= any(char in "\r\n" for char in source[index:end])
            index = end
            continue
        if c_mode and source[index] == "'":
            end = index + 1
            while end < len(source):
                if source[end] == "\\":
                    end += 2
                    continue
                if source[end] == "'":
                    end += 1
                    break
                if source[end] in "\r\n":
                    raise DiffError("unterminated character literal")
                end += 1
            else:
                raise DiffError("unterminated character literal")
            add("character", end)
            index = end
            continue
        if c_mode and source.startswith("\\\r\n", index):
            add("splice", index + 3)
            index += 3
            continue
        if c_mode and source.startswith("\\\n", index):
            add("splice", index + 2)
            index += 2
            continue
        if not c_mode and source.startswith("#/", index):
            end = _scan_regex(source, index)
            add("regex", end)
            index = end
            continue
        opening = None if c_mode else _string_open(source, index)
        if c_mode and source[index] == '"':
            opening = (0, '"')
        if opening is not None:
            if c_mode:
                end = index + 1
                while end < len(source):
                    if source[end] == "\\":
                        end += 2
                    elif source[end] == '"':
                        end += 1
                        break
                    elif source[end] in "\r\n":
                        raise DiffError("unterminated string literal")
                    else:
                        end += 1
                else:
                    raise DiffError("unterminated string literal")
            else:
                end = _scan_string_correct(source, index, opening)
            add("string", end)
            index = end
            continue
        char = source[index]
        if char.isascii() and char.isdigit():
            match = NUMBER_PATTERN.match(source, index)
            if match is not None:
                add("number", match.end())
                index = match.end()
                continue
        if char.isalnum() or char == "_" or ord(char) > 127:
            end = index + 1
            while end < len(source):
                next_char = source[end]
                if next_char.isalnum() or next_char == "_" or ord(next_char) > 127:
                    end += 1
                else:
                    break
            add("word", end)
            index = end
            continue
        if char == "/" and not c_mode:
            regex_end = _bare_regex_end(source, index, tokens)
            if regex_end is not None:
                add("regex", regex_end)
                index = regex_end
                continue
        if char in OPERATOR_CHARS:
            end = index + 1
            while end < len(source) and source[end] in OPERATOR_CHARS:
                if source.startswith("//", end) or source.startswith("/*", end):
                    break
                end += 1
            add("operator", end)
            index = end
            continue
        add("punctuation", index + 1)
        index += 1
    return tuple(tokens)


def _rename_forms(renames: dict[str, str]) -> list[tuple[str, str]]:
    forms: list[tuple[str, str]] = []
    basename_targets: dict[str, set[str]] = {}
    for old, new in renames.items():
        old_path = PurePosixPath(old)
        new_path = PurePosixPath(new)
        basename_targets.setdefault(old_path.name, set()).add(new_path.name)
        forms.append((old, new))
    for old, targets in basename_targets.items():
        if len(targets) == 1:
            forms.append((old, next(iter(targets))))
    unique = {pair for pair in forms if pair[0] and pair[1]}
    return sorted(unique, key=lambda pair: (-len(pair[0]), pair[0], pair[1]))


# Every string and comment asks for the matcher, and building it reads the whole map. The key is
# the map's content, so a changed map never gets an old matcher.
@functools.lru_cache(maxsize=4)
def _rename_matcher(items: tuple[tuple[str, str], ...]) -> tuple[re.Pattern[str], dict[str, str]] | None:
    forms = _rename_forms(dict(items))
    if not forms:
        return None
    alternatives = "|".join(re.escape(old) for old, _new in forms)
    pattern = re.compile(r"(?<![\w])(?:" + alternatives + r")(?![\w])")
    return pattern, {old: new for old, new in forms}


def _normalize_renamed_text(text: str, renames: dict[str, str]) -> str:
    matcher = _rename_matcher(tuple(renames.items()))
    if matcher is None:
        return text
    pattern, replacements = matcher
    return pattern.sub(lambda match: replacements[match.group(0)], text)


def _normalize_swift_string(text: str, renames: dict[str, str]) -> str:
    opening = _string_open(text, 0)
    if opening is None:
        return text
    hashes, delimiter = opening
    start = hashes + len(delimiter)
    closing = delimiter + "#" * hashes
    output: list[str] = [text[:start]]
    literal_start = start
    index = start
    while index < len(text):
        if text.startswith(closing, index):
            output.append(_normalize_renamed_text(text[literal_start:index], renames))
            output.append(text[index:])
            return "".join(output)
        if text[index] == "\\":
            marker_end = index + 1
            while marker_end < len(text) and text[marker_end] == "#":
                marker_end += 1
            if marker_end - index - 1 == hashes and marker_end < len(text):
                if text[marker_end] == "(":
                    output.append(_normalize_renamed_text(text[literal_start:index], renames))
                    end = _scan_interpolation(text, marker_end + 1)
                    output.append(text[index:end])
                    index = end
                    literal_start = end
                    continue
                if text[marker_end] == '"':
                    index = marker_end + 1
                    continue
            index += 2
            continue
        index += 1
    return text


def _compare_swift(old: str, new: str, renames: dict[str, str]) -> bool:
    return _compare_c_family(old, new, renames, c_mode=False)


def _compare_c_family(old: str, new: str, renames: dict[str, str], *, c_mode: bool) -> bool:
    if old == new:
        return False
    old_tokens = swift_tokens(old, c_mode=c_mode)
    new_tokens = swift_tokens(new, c_mode=c_mode)

    def normalized(tokens: Iterable[SwiftToken]) -> tuple[tuple[str, str, bool, bool], ...]:
        return tuple(
            (token.kind,
             (_normalize_renamed_text(token.text, renames) if c_mode else
              _normalize_swift_string(token.text, renames))
             if token.kind == "string" else token.text,
             token.line_break,
             token.trivia)
            for token in tokens
        )

    return normalized(old_tokens) != normalized(new_tokens)


def _compare_python(old: str, new: str, renames: dict[str, str]) -> bool:
    try:
        old_tree = ast.parse(old)
        new_tree = ast.parse(new)
    except SyntaxError as error:
        raise DiffError(f"cannot parse Python source: {error}") from error

    class RenameStrings(ast.NodeTransformer):
        def visit_Constant(self, node: ast.Constant) -> ast.AST:
            if isinstance(node.value, str):
                node.value = _normalize_renamed_text(node.value, renames)
            return node

    old_tree = RenameStrings().visit(old_tree)
    new_tree = RenameStrings().visit(new_tree)
    return ast.dump(old_tree) != ast.dump(new_tree)


def _shell_comment_start(line: str) -> int | None:
    quote: str | None = None
    index = 0
    word_started = False
    while index < len(line):
        char = line[index]
        if quote == "'":
            if char == "'":
                quote = None
            word_started = True
        elif quote == '"':
            if char == "\\":
                index += 1
            elif char == '"':
                quote = None
            word_started = True
        elif char == "\\":
            word_started = True
            index += 1
        elif char in ("'", '"'):
            quote = char
            word_started = True
        elif char == "#":
            if not word_started:
                return index
            word_started = True
        elif char.isspace():
            word_started = False
        elif char in ";|&()<>":
            word_started = False
        else:
            word_started = True
        index += 1
    return None


def _shell_tokens(line: str, renames: dict[str, str]) -> tuple[str, ...]:
    line = _normalize_renamed_text(line, renames)
    comment = _shell_comment_start(line)
    if comment is not None:
        line = line[:comment]
    tokens: list[str] = []
    word: list[str] = []
    quote: str | None = None
    index = 0

    def finish_word() -> None:
        if word:
            tokens.append("".join(word))
            word.clear()

    while index < len(line):
        char = line[index]
        if quote == "'":
            word.append(char)
            if char == "'":
                quote = None
            index += 1
            continue
        if quote == '"':
            word.append(char)
            if char == "\\" and index + 1 < len(line):
                index += 1
                word.append(line[index])
            elif char == '"':
                quote = None
            index += 1
            continue
        if char == "\\" and index + 1 < len(line):
            word.extend((char, line[index + 1]))
            index += 2
            continue
        if char in ("'", '"'):
            quote = char
            word.append(char)
            index += 1
            continue
        if char.isspace():
            finish_word()
            index += 1
            continue
        operator = next((item for item in SHELL_OPERATORS if line.startswith(item, index)), None)
        if operator is None and char in ";|&()<>" :
            operator = char
        if operator is not None:
            finish_word()
            tokens.append(operator)
            index += len(operator)
            continue
        word.append(char)
        index += 1
    finish_word()
    return tuple(tokens)


def _heredoc_delimiters(line: str) -> list[tuple[str, bool]]:
    comment = _shell_comment_start(line)
    if comment is not None:
        line = line[:comment]
    delimiters: list[tuple[str, bool]] = []
    quote: str | None = None
    index = 0
    while index < len(line):
        char = line[index]
        if quote == "'":
            if char == "'":
                quote = None
            index += 1
            continue
        if quote == '"':
            if char == "\\":
                index += 2
            else:
                if char == '"':
                    quote = None
                index += 1
            continue
        if char == "\\":
            index += 2
            continue
        if char in ("'", '"'):
            quote = char
            index += 1
            continue
        arithmetic_end = None
        if line.startswith("$((", index):
            arithmetic_end = index + 3
        elif line.startswith("((", index) and (index == 0 or line[index - 1].isspace() or line[index - 1] in ";|&"):
            arithmetic_end = index + 2
        if arithmetic_end is not None:
            depth = 2 if line.startswith("$((", index) or line.startswith("((", index) else 0
            cursor = arithmetic_end
            while cursor < len(line):
                if line[cursor] == "\\":
                    cursor += 2
                    continue
                if line[cursor] == "(":
                    depth += 1
                elif line[cursor] == ")":
                    depth -= 1
                    if depth == 0:
                        if cursor + 1 < len(line) and line[cursor + 1] == ")":
                            cursor += 2
                        else:
                            cursor += 1
                        break
                cursor += 1
            index = cursor
            continue
        if line.startswith("<<<", index):
            index += 3
            continue
        if line.startswith("<<", index):
            index += 2
            strip_tabs = index < len(line) and line[index] == "-"
            if strip_tabs:
                index += 1
            while index < len(line) and line[index].isspace():
                index += 1
            if index < len(line) and line[index] in ("'", '"'):
                marker = line[index]
                index += 1
                value: list[str] = []
                while index < len(line) and line[index] != marker:
                    if line[index] == "\\" and index + 1 < len(line):
                        index += 1
                    value.append(line[index])
                    index += 1
                if index < len(line):
                    index += 1
                delimiter = "".join(value)
            else:
                start = index
                while index < len(line) and not line[index].isspace() and line[index] not in ";|&()<>" :
                    if line[index] == "\\" and index + 1 < len(line):
                        index += 1
                    index += 1
                delimiter = line[start:index].replace("\\", "")
            if delimiter:
                delimiters.append((delimiter, strip_tabs))
            continue
        index += 1
    return delimiters


@dataclass(frozen=True)
class ShellLine:
    token: tuple[str, ...] | None
    inserted_line_allowed: bool
    text: str
    in_heredoc: bool = False
    in_quote: bool = False
    follows_continuation: bool = False
    certain: bool = True
    comment_start: int | None = None


def _shell_lines(source: str, renames: dict[str, str]) -> list[ShellLine]:
    lines = source.splitlines(keepends=True)
    parsed: list[ShellLine] = []
    pending: list[tuple[str, bool]] = []
    quote: str | None = None
    continued = False
    certain = True
    for raw_line in lines:
        line = raw_line.rstrip("\r\n")
        in_heredoc = bool(pending)
        in_quote = quote is not None
        follows_continuation = continued
        if pending:
            delimiter, strip_tabs = pending[0]
            parsed.append(ShellLine(("HEREDOC", _normalize_renamed_text(line, renames)), False,
                                    raw_line, True, in_quote, follows_continuation, certain, None))
            candidate = line.lstrip("\t") if strip_tabs else line
            if candidate == delimiter:
                pending.pop(0)
            continued = False
            continue
        comment = None if quote is not None else _shell_comment_start(line)
        code = line if comment is None else line[:comment]
        # Track shell quotes across physical lines. A quote left open at the
        # end of a line makes every following physical line part of that word.
        scan = code
        index = 0
        while index < len(scan):
            char = scan[index]
            if quote == "'":
                if char == "'":
                    quote = None
            elif quote == '"':
                if char == "\\":
                    index += 1
                elif char == '"':
                    quote = None
            elif char == "\\":
                index += 1
            elif char in ("'", '"'):
                quote = char
            index += 1
        trailing_slashes = len(line) - len(line.rstrip("\\"))
        continued = bool(trailing_slashes % 2) and quote != "'"
        line_comment = comment is not None or (quote is None and line.lstrip(" ").startswith("#"))
        whole_line_comment = (comment is not None and not line[:comment].strip())
        safe = (not in_heredoc and not in_quote and not follows_continuation and certain
                and (not line.strip() or whole_line_comment))
        token = None if not line.strip() else (("LINE", _normalize_renamed_text(line, renames)),)
        parsed.append(ShellLine(token, safe, raw_line, False, in_quote, follows_continuation,
                                certain, comment))
        pending.extend(_heredoc_delimiters(code))
        if re.search(r"<<-?\s*$", code):
            certain = False
    return parsed


def _compare_shell(old: str, new: str, renames: dict[str, str]) -> bool:
    # Identical bytes are always identical logic, regardless of shell syntax.
    if old == new:
        return False

    old_parsed = _shell_lines(old, renames)
    new_parsed = _shell_lines(new, renames)

    def body(line: ShellLine) -> str:
        return line.text.rstrip("\r\n")

    def whole_comment(line: ShellLine) -> bool:
        if line.in_heredoc or line.in_quote or line.follows_continuation or not line.certain:
            return False
        value = body(line)
        return line.comment_start is not None and not value[:line.comment_start].strip()

    def ignorable(line: ShellLine) -> bool:
        return line.inserted_line_allowed and (not body(line).strip() or whole_comment(line))

    def line_key(line: ShellLine) -> tuple[object, ...]:
        if line.in_heredoc:
            return ("heredoc", _normalize_renamed_text(line.text, renames))
        value = body(line)
        comment_start = line.comment_start
        if comment_start is not None and not line.in_quote:
            value = value[:comment_start]
        return ("line", _normalize_renamed_text(value, renames), line.text[len(body(line)):])

    # A shebang selects the interpreter, so it remains significant.
    old_shebang = old_parsed[0].text if old_parsed and body(old_parsed[0]).startswith("#!") else None
    new_shebang = new_parsed[0].text if new_parsed and body(new_parsed[0]).startswith("#!") else None
    if old_shebang != new_shebang:
        return True
    old_index = 1 if old_shebang is not None else 0
    new_index = 1 if new_shebang is not None else 0

    while new_index < len(new_parsed):
        current = new_parsed[new_index]
        if old_index < len(old_parsed) and line_key(old_parsed[old_index]) == line_key(current):
            old_index += 1
            new_index += 1
            continue
        if ignorable(current):
            if old_index < len(old_parsed) and ignorable(old_parsed[old_index]):
                old_index += 1
            new_index += 1
            continue
        return True

    return any(not ignorable(line) for line in old_parsed[old_index:])


def compare_source(old: bytes, new: bytes, path: str, renames: dict[str, str]) -> bool:
    """Compare a file pair using the rule for its extension.

    Args:
        old: Original file bytes.
        new: Updated file bytes.
        path: Original relative file path.
        renames: Old-to-new path mappings used to normalize references.

    Returns:
        Whether the pair differs in logic.
    """
    if old == new:
        return False
    suffix = PurePosixPath(path).suffix.lower()
    if suffix not in CODE_SUFFIXES:
        return old != new
    try:
        old_text = old.decode("utf-8")
        new_text = new.decode("utf-8")
    except UnicodeDecodeError as error:
        raise DiffError(f"cannot decode {path} as UTF-8") from error
    try:
        if suffix in {".swift", ".m", ".h", ".c"}:
            if suffix == ".swift":
                return _compare_swift(old_text, new_text, renames)
            return _compare_c_family(old_text, new_text, renames, c_mode=True)
        if suffix == ".py":
            return _compare_python(old_text, new_text, renames)
        return _compare_shell(old_text, new_text, renames)
    except DiffError as error:
        raise DiffError(f"{path}: {error}") from error


def _normalize_path(value: str) -> str:
    path = PurePosixPath(value.replace("\\", "/"))
    if path.is_absolute() or ".." in path.parts:
        raise DiffError(f"invalid relative path: {value}")
    return str(path)


def _load_renames(path: str | None) -> dict[str, str]:
    if path is None:
        return {}
    try:
        value = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise DiffError(f"cannot read rename map {path}: {error}") from error
    if not isinstance(value, dict):
        raise DiffError("rename map must be a JSON object")
    renames: dict[str, str] = {}
    targets: set[str] = set()
    for old, new in value.items():
        if not isinstance(old, str) or not isinstance(new, str):
            raise DiffError("rename paths must be strings")
        old_path = _normalize_path(old)
        new_path = _normalize_path(new)
        if old_path in renames or new_path in targets:
            raise DiffError("rename paths must be unique")
        renames[old_path] = new_path
        targets.add(new_path)
    return renames


def _git(repo: Path, *arguments: str, check: bool = True) -> bytes:
    try:
        result = subprocess.run(
            ["git", "-C", str(repo), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError as error:
        raise DiffError(f"cannot run git: {error}") from error
    if check and result.returncode != 0:
        message = result.stderr.decode("utf-8", errors="replace").strip()
        raise DiffError(message or "git command failed")
    return result.stdout


def _verify_commit(repo: Path, revision: str) -> None:
    try:
        result = subprocess.run(
            ["git", "-C", str(repo), "rev-parse", "--verify", "--quiet",
             f"{revision}^{{commit}}"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError as error:
        raise DiffError(f"cannot run git: {error}") from error
    if result.returncode == 0:
        return
    if result.returncode == 1:
        raise DiffError(f"unknown revision {revision}")
    message = result.stderr.decode("utf-8", errors="replace").strip()
    raise DiffError(message or "git command failed")


def _git_exists(repo: Path, revision: str, path: str) -> bool:
    result = subprocess.run(
        ["git", "-C", str(repo), "cat-file", "-e", f"{revision}:{path}"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    return result.returncode == 0


def _git_content(repo: Path, revision: str, path: str) -> bytes:
    return _git(repo, "show", f"{revision}:{path}")


def _worktree_content(repo: Path, path: str) -> bytes:
    file_path = repo.joinpath(*PurePosixPath(path).parts)
    try:
        if file_path.is_symlink():
            return os.readlink(file_path).encode("utf-8")
        return file_path.read_bytes()
    except OSError as error:
        raise DiffError(f"cannot read {path}: {error}") from error


def _in_paths(path: str, scopes: Sequence[str]) -> bool:
    if not scopes:
        return True
    return any(path == scope or path.startswith(scope.rstrip("/") + "/") for scope in scopes)


def _write_line(line: str, *, file=None) -> None:
    stream = sys.stdout if file is None else file
    stream.buffer.write(
        (line + "\n").encode(stream.encoding or "utf-8", errors="surrogateescape")
    )


def _repo_compare(args: argparse.Namespace, renames: dict[str, str]) -> int:
    repo = Path(args.repo).resolve()
    base = args.base
    _verify_commit(repo, base)
    target = args.head
    if target is not None:
        _git(repo, "rev-parse", "--verify", f"{target}^{{commit}}")
    changed = _git(repo, "diff", "--name-only", "-z", "--no-renames", base, *([target] if target else []), "--")
    changed_paths = {_normalize_path(os.fsdecode(item)) for item in changed.split(b"\0") if item}
    if target is None:
        untracked = _git(repo, "ls-files", "--others", "-z")
        changed_paths.update(
            _normalize_path(os.fsdecode(item)) for item in untracked.split(b"\0") if item
        )
    old_paths: set[str] = set()
    new_paths: set[str] = set()
    for path in changed_paths:
        old_exists = _git_exists(repo, base, path)
        if old_exists:
            old_paths.add(path)
        if target is None:
            exists_now = (repo.joinpath(*PurePosixPath(path).parts).exists()
                          or repo.joinpath(*PurePosixPath(path).parts).is_symlink())
        else:
            exists_now = _git_exists(repo, target, path)
        if exists_now:
            new_paths.add(path)

    pairs: list[tuple[str, str]] = []
    for old_path, new_path in renames.items():
        if (old_path in old_paths or new_path in new_paths) and old_path in old_paths and new_path in new_paths:
            if _in_paths(old_path, args.paths) or _in_paths(new_path, args.paths):
                pairs.append((old_path, new_path))
            old_paths.discard(old_path)
            new_paths.discard(new_path)
    for path in sorted(old_paths & new_paths):
        if _in_paths(path, args.paths):
            pairs.append((path, path))
        old_paths.discard(path)
        new_paths.discard(path)
    only_old = sorted(path for path in old_paths if _in_paths(path, args.paths))
    only_new = sorted(path for path in new_paths if _in_paths(path, args.paths))
    changes: list[str] = []
    files_checked = len(pairs) + len(only_old) + len(only_new)
    for old_path, new_path in sorted(pairs):
        old_content = _git_content(repo, base, old_path)
        new_content = (_worktree_content(repo, new_path) if target is None
                       else _git_content(repo, target, new_path))
        try:
            if compare_source(old_content, new_content, old_path, renames):
                changes.append(old_path)
        except DiffError as error:
            changes.append(old_path)
            _write_line(f"logic_diff.py: {error}", file=sys.stderr)
    changes.extend(f"only-old {path}" for path in only_old)
    changes.extend(f"only-new {path}" for path in only_new)
    for path in changes:
        _write_line(path)
    _write_line(f"logic_changes={len(changes)} files_checked={files_checked}")
    return 1 if changes else 0


def _read_remove_paths(old_dir: Path, new_dir: Path) -> set[str]:
    # A fork keeps its pin file under fork/, which the folder walk leaves out.
    configs = [root / name for root in (new_dir, old_dir) for name in ("UPSTREAM.json", "fork/UPSTREAM.json")]
    for config in configs:
        if not config.is_file():
            continue
        try:
            value = json.loads(config.read_text(encoding="utf-8"))
        except (OSError, UnicodeError, json.JSONDecodeError) as error:
            raise DiffError(f"cannot read {config}: {error}") from error
        raw = value.get("remove", []) if isinstance(value, dict) else []
        if not isinstance(raw, list):
            raise DiffError("UPSTREAM.json remove must be a list")
        return {_normalize_path(item) for item in raw if isinstance(item, str)}
    return set()


def _ignored_folder_path(path: str, remove_paths: set[str]) -> bool:
    parts = PurePosixPath(path).parts
    if "fork" in parts or ".git" in parts:
        return True
    return any(path == item or path.startswith(item.rstrip("/") + "/") for item in remove_paths)


def _folder_files(root: Path, remove_paths: set[str]) -> set[str]:
    found: set[str] = set()

    def fail_walk(error: OSError) -> None:
        raise DiffError(f"cannot read {error.filename}: {error}") from error

    for current, directories, filenames in os.walk(root, followlinks=False, onerror=fail_walk):
        current_path = Path(current)
        relative = current_path.relative_to(root).as_posix()
        directories[:] = [
            name for name in directories
            if name not in {"fork", ".git"}
            and not _ignored_folder_path(
                f"{relative}/{name}" if relative != "." else name, remove_paths
            )
        ]
        for filename in filenames:
            candidate = current_path / filename
            path = candidate.relative_to(root).as_posix()
            if candidate.suffix.lower() in CODE_SUFFIXES and not _ignored_folder_path(path, remove_paths):
                found.add(path)
    return found


def _folder_compare(args: argparse.Namespace, renames: dict[str, str]) -> int:
    old_dir = Path(args.old_dir).resolve()
    new_dir = Path(args.new_dir).resolve()
    for directory in (old_dir, new_dir):
        if not directory.is_dir():
            raise DiffError(f"not a folder: {directory}")
    remove_paths = _read_remove_paths(old_dir, new_dir)
    old_files = _folder_files(old_dir, remove_paths)
    new_files = _folder_files(new_dir, remove_paths)
    results: list[str] = []
    paired_new: set[str] = set()
    for old_path in sorted(old_files):
        new_path = renames.get(old_path, old_path)
        if new_path not in new_files:
            results.append(f"only-old {old_path}")
            continue
        paired_new.add(new_path)
        try:
            old_content = (old_dir / old_path).read_bytes()
            new_content = (new_dir / new_path).read_bytes()
        except OSError as error:
            raise DiffError(f"cannot read {old_path} or {new_path}: {error}") from error
        try:
            if compare_source(old_content, new_content, old_path, renames):
                results.append(old_path)
        except DiffError as error:
            results.append(old_path)
            _write_line(f"logic_diff.py: {error}", file=sys.stderr)
    for new_path in sorted(new_files - paired_new):
        results.append(f"only-new {new_path}")
    for line in results:
        _write_line(line)
    if args.write:
        try:
            Path(args.write).write_text("\n".join(results) + ("\n" if results else ""),
                                       encoding="utf-8")
        except OSError as error:
            raise DiffError(f"cannot write {args.write}: {error}") from error
    if args.expect:
        try:
            expected = Path(args.expect).read_text(encoding="utf-8").splitlines()
        except (OSError, UnicodeError) as error:
            raise DiffError(f"cannot read {args.expect}: {error}") from error
        if expected == results:
            _write_line(f"delta=same files={len(results)}")
            return 0
        expected_counts = Counter(expected)
        actual_counts = Counter(results)
        for line in expected:
            if expected_counts[line] > actual_counts[line]:
                _write_line(f"expected-only {line}")
                expected_counts[line] -= 1
        for line in results:
            if actual_counts[line] > expected.count(line):
                _write_line(f"actual-only {line}")
                actual_counts[line] -= 1
        _write_line("delta=changed")
        return 1
    return int(bool(results))


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group(required=True)
    modes.add_argument("--repo")
    modes.add_argument("--old-dir")
    parser.add_argument("--new-dir")
    parser.add_argument("--base")
    target = parser.add_mutually_exclusive_group()
    target.add_argument("--head")
    target.add_argument("--worktree", action="store_true")
    parser.add_argument("--path", dest="paths", action="append", default=[])
    parser.add_argument("--renames")
    folder_output = parser.add_mutually_exclusive_group()
    folder_output.add_argument("--write")
    folder_output.add_argument("--expect")
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    """Run the selected comparison mode and return its process status."""
    parser = _parser()
    args = parser.parse_args(argv)
    try:
        renames = _load_renames(args.renames)
        if args.repo:
            if not args.base or args.new_dir or args.write or args.expect:
                parser.error("repository mode requires --base and does not accept folder options")
            if not args.head and not args.worktree:
                parser.error("repository mode requires --head or --worktree")
            args.paths = [_normalize_path(path) for path in args.paths]
            return _repo_compare(args, renames)
        if not args.new_dir or args.base or args.head or args.worktree or args.paths:
            parser.error("folder mode requires --new-dir and does not accept repository options")
        return _folder_compare(args, renames)
    except DiffError as error:
        _write_line(f"logic_diff.py: {error}", file=sys.stderr)
        return 2


def _scan_string_correct(text: str, start: int, opening: tuple[int, str]) -> int:
    """Scan a Swift string, consuming each escape marker and escaped character."""
    quote_start = start
    while quote_start < len(text) and text[quote_start] == "#":
        quote_start += 1
    hashes = quote_start - start
    delimiter = '"""' if text.startswith('"""', quote_start) else '"'
    index = quote_start + len(delimiter)
    closing = delimiter + "#" * hashes

    while index < len(text):
        if text.startswith(closing, index):
            return index + len(closing)
        if text[index] == "\\":
            marker_end = index + 1
            if text.startswith("#" * hashes, marker_end):
                marker_end += hashes
                if marker_end < len(text):
                    if text[marker_end] == "(":
                        index = _scan_interpolation(text, marker_end + 1)
                    else:
                        index = marker_end + 1
                    continue
            index += 1
            continue
        index += 1
    raise DiffError("unterminated string literal")


if __name__ == "__main__":
    raise SystemExit(main())
