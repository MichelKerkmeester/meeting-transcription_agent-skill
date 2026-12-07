#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Mechanical Apply
# ───────────────────────────────────────────────────────────────
"""Insert the file header and normalize the comments of a file list.

Usage: python3 -I apply_mechanical.py --repo <folder> --files <file list> [--renames <json>] [--dry-run]
Output: one line per skipped path, per trailing comment left in place, per
    file whose comments are left alone and per inserted header, then
    changed=<n> headers=<n> capitalized=<n> moved=<n> skipped=<n>

Options:
    --repo      folder every path in the file list is relative to
    --files     file with one path per line, blank lines and # lines are ignored
    --renames   JSON map from old path to new path. A mapped file takes its
                header name from the old stem, so a renamed file keeps the
                capitals its first name had
    --dry-run   report the same lines and write nothing

The tool inserts the three line header, capitalizes the first letter of a plain
line comment that starts lowercase and is not exempt, and moves a trailing
comment to its own line above at the indentation of the code line. A string, a
block comment, a doc comment, a `// MARK:` line and every code token are left
alone, so a second run changes nothing. A shell file gets the header and nothing
else. A Python file gets the header and the capital letter of a whole line
comment, which is found with `tokenize`; a line that holds code is never touched.
A trailing comment that holds an issue id, starts with a directive such as
`swiftlint:disable:this`, sits in shell or Python, or stands on a line that
starts or ends inside a multi-line string or a block comment keeps its line and
is reported as kept-trailing; its first letter is still capitalized
in place outside Python. A file whose literals cannot be scanned with certainty
gets the header and nothing else, reported as kept. A listed path that leaves
the --repo folder stops the run before any file is written. A byte order mark stays the
first bytes, every line ending is kept and a file without a final newline stays
without one. Line numbers in the reports are those of the file as it was read.
"""

from __future__ import annotations

import argparse
import io
import json
import posixpath
import re
import sys
import tokenize
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Iterable, Mapping, Sequence

RULE_CHAR = "\u2500"
RULE_WIDTH = 63

BOM = "\ufeff"

# The same eight words in the same order as the renaming tool holds. A tool
# that runs under `python3 -I` cannot import its neighbour, so a test holds the
# two lists equal.
BRAND_WORDS = ("ICloud", "ChatGPT", "CoreML", "OpenAI", "LiteRT", "RoPE", "IPhone", "QoL")
MARKER_BASE = 0xE000
MARKER_LIMIT = MARKER_BASE + len(BRAND_WORDS)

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
        "type:",
        "fmt:",
        "pragma",
        "eslint",
    }
)
URL_WORDS = frozenset({"http", "https"})
IDENTIFIER_CHARS = "_.(:/="
ISSUE_ID = re.compile(r"(#\d{2,}|\bPR \d+|\bissue \d+)", re.IGNORECASE)
MARK_LINE = re.compile(r"//\s*MARK:")
ENCODING_LINE = re.compile(r"^#.*coding[:=]\s*[-_\w.]+")

# A first word that names something in the file's own code keeps its spelling,
# because a capital would make it a different name. The checker holds the same
# three values and a test holds them equal.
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

# A slash after one of these characters continues an expression, so it is the
# division operator. Everything else may open a bare regex literal, which this
# tool never reads.
EXPRESSION_END = ")]}\"'"
REGEX_PREFIX_KEYWORDS = frozenset(
    {"return", "case", "in", "where", "is", "as", "try", "await", "throw", "else"}
)
# In `try! /a/` and `as? /a/` the mark belongs to the keyword, so the slash
# after it can still open a regex literal.
MARKED_KEYWORDS = frozenset({"try", "as"})

LANGUAGES = {
    ".swift": "swift",
    ".m": "c",
    ".h": "c",
    ".c": "c",
    ".sh": "shell",
    ".py": "python",
}


@dataclass(frozen=True)
class Comment:
    """One comment found by a scanner.

    Attributes:
        kind: plain, other, block or shebang
        start: offset of the first character
        end: offset one past the last character
        line: zero based line the comment starts on
        text: the comment text without its line ending
    """

    kind: str
    start: int
    end: int
    line: int
    text: str


@dataclass(frozen=True)
class Scan:
    """What one scanner found in a file.

    Attributes:
        masked: the content with every comment blanked
        comments: the comments found, in file order
        reason: why the literals cannot be scanned with certainty, else empty
        inside: zero based lines that start or end inside a multi-line string or
            a block comment, so a line inserted above them would land in it
    """

    masked: str
    comments: list[Comment]
    reason: str = ""
    inside: frozenset[int] = frozenset()


@dataclass(frozen=True)
class Plan:
    """The new content of one file and what the edit did.

    Attributes:
        text: content after the edit
        header_added: 1 when a header was inserted, else 0
        capitalized: number of comments whose first letter was capitalized
        moved: number of trailing comments moved to their own line
        kept: one based line numbers of trailing comments left in place
        skip_reason: why the file is skipped, empty when it is processed
        kept_reason: why only the header is inserted, empty when comments run
    """

    text: str
    header_added: int = 0
    capitalized: int = 0
    moved: int = 0
    kept: tuple[int, ...] = ()
    skip_reason: str = ""
    kept_reason: str = ""


def _split_lines(text: str) -> list[str]:
    """Split on newlines only, keeping the end of every line.

    Args:
        text: file content

    Returns:
        The lines, each one still holding its line ending when it had one
    """
    parts = text.split("\n")
    lines = [part + "\n" for part in parts[:-1]]
    if parts[-1]:
        lines.append(parts[-1])
    return lines


def _split_ending(line: str) -> tuple[str, str]:
    """Separate a line from its line ending.

    Args:
        line: one line, with or without its ending

    Returns:
        The line without its ending and the ending itself
    """
    end = len(line)
    while end and line[end - 1] in "\r\n":
        end -= 1
    return line[:end], line[end:]


def _newline_style(text: str) -> str:
    """Report the line ending the file uses.

    Args:
        text: file content

    Returns:
        "\\r\\n" when the first line ends that way, else "\\n"
    """
    index = text.find("\n")
    if index < 0:
        return "\n"
    return "\r\n" if index and text[index - 1] == "\r" else "\n"


def _line_starts(text: str) -> list[int]:
    """Collect the offset where every line begins.

    Args:
        text: file content

    Returns:
        One offset per line, in order
    """
    starts = [0]
    for index, char in enumerate(text):
        if char == "\n":
            starts.append(index + 1)
    return starts


def _blank(buffer: list[str], start: int, end: int) -> None:
    """Replace a span with spaces, so offsets and line numbers survive.

    Args:
        buffer: one character per offset
        start: first offset to blank
        end: offset one past the last one
    """
    for index in range(start, min(end, len(buffer))):
        if buffer[index] != "\n":
            buffer[index] = " "


def _block_end(text: str, start: int) -> int:
    """Find the end of a block comment, allowing nesting.

    Args:
        text: file content
        start: offset of the opening slash

    Returns:
        Offset one past the closing slash
    """
    depth = 0
    index = start
    size = len(text)
    while index < size:
        if text.startswith("/*", index):
            depth += 1
            index += 2
            continue
        if text.startswith("*/", index):
            depth -= 1
            index += 2
            if depth == 0:
                return index
            continue
        index += 1
    return size


def _string_end(text: str, start: int, hashes: int, swift: bool) -> int | None:
    """Find the end of a string literal, raw or not, single or triple quoted.

    Args:
        text: file content
        start: offset of the first quote
        hashes: number of hashes in front of the quote, 0 for a plain string
        swift: True for a Swift file, where a string may hold interpolation

    Returns:
        Offset one past the closing quote, or None when the literal never ends
    """
    size = len(text)
    quotes = 3 if text.startswith('"""', start) else 1
    closer = '"' * quotes + "#" * hashes
    index = start + quotes
    while index < size:
        char = text[index]
        if hashes == 0 and char == "\\":
            if swift and quotes == 1 and text.startswith("\\(", index):
                end = _interpolation_end(text, index + 1, swift)
                if end is None:
                    return None
                index = end
                continue
            index += 2
            continue
        if text.startswith(closer, index):
            return index + len(closer)
        if char == "\n" and quotes == 1:
            return None
        index += 1
    return None


def _interpolation_end(text: str, start: int, swift: bool) -> int | None:
    """Find the end of a string interpolation, which may nest strings.

    Args:
        text: file content
        start: offset of the opening parenthesis of the interpolation
        swift: True for a Swift file

    Returns:
        Offset one past the closing parenthesis, or None when it never closes
    """
    size = len(text)
    depth = 0
    index = start
    while index < size:
        char = text[index]
        if char == "(":
            depth += 1
            index += 1
            continue
        if char == ")":
            depth -= 1
            index += 1
            if depth == 0:
                return index
            continue
        if char == '"':
            end = _string_end(text, index, 0, swift)
            if end is None:
                return None
            index = end
            continue
        if char == "#":
            end, literal = _hash_token_end(text, index, swift)
            if not literal:
                index = end
                continue
            if end is None:
                return None
            index = end
            continue
        if text.startswith("//", index):
            end = text.find("\n", index)
            index = size if end < 0 else end
            continue
        if text.startswith("/*", index):
            index = _block_end(text, index)
            continue
        index += 1
    return None


def _hash_open(text: str, start: int) -> tuple[int, int]:
    """Count the hashes that open a raw string or an extended regex literal.

    Args:
        text: file content
        start: offset of the first hash

    Returns:
        The offset past the hashes and how many hashes stood there
    """
    size = len(text)
    cursor = start
    while cursor < size and text[cursor] == "#":
        cursor += 1
    return cursor, cursor - start


def _regex_end(text: str, start: int, hashes: int) -> int | None:
    """Find the end of an extended regex literal, as in #/a//b/#.

    Args:
        text: file content
        start: offset of the opening slash
        hashes: number of hashes that opened the literal

    Returns:
        Offset one past the closing slash and its hashes, or None
    """
    size = len(text)
    closer = "/" + "#" * hashes
    index = start + 1
    while index < size:
        if text[index] == "\\":
            index += 2
            continue
        if text.startswith(closer, index):
            return index + len(closer)
        index += 1
    return None


def _hash_token_end(text: str, start: int, swift: bool) -> tuple[int | None, bool]:
    """Find the literal that opens at a hash, when one opens there.

    Args:
        text: file content
        start: offset of the first hash
        swift: True for a Swift file

    Returns:
        The end of the literal and True when a literal opens at the hash, or the
        offset past the hashes and False when the hash is plain code. The end is
        None when the literal never closes.
    """
    cursor, hashes = _hash_open(text, start)
    if not swift:
        return cursor, False
    if cursor < len(text) and text[cursor] == '"':
        return _string_end(text, cursor, hashes, swift), True
    if cursor < len(text) and text[cursor] == "/":
        return _regex_end(text, cursor, hashes), True
    return cursor, False


def _char_end(text: str, start: int) -> int | None:
    """Find the end of a character literal.

    Args:
        text: file content
        start: offset of the opening quote

    Returns:
        Offset one past the closing quote, or None when this is no literal
    """
    size = len(text)
    index = start + 1
    if index < size and text[index] == "\\":
        index += 2
    while index < size:
        char = text[index]
        if char == "'":
            return index + 1
        if char == "\n":
            return None
        index += 1
    return None


def _word_before(text: str, index: int) -> str:
    """Report the word that stands in front of an offset.

    Args:
        text: file content
        index: offset of the character that ends the word

    Returns:
        The letters, digits and underscores left of the offset
    """
    cursor = index - 1
    while cursor >= 0 and text[cursor] in " \t":
        cursor -= 1
    end = cursor + 1
    while cursor >= 0 and (text[cursor].isalnum() or text[cursor] == "_"):
        cursor -= 1
    return text[cursor + 1 : end]


def _starts_bare_regex(text: str, index: int, previous: str) -> bool:
    """Report whether a slash may open a bare regex literal.

    Args:
        text: file content
        index: offset of the slash
        previous: last significant character of the code in front of it

    Returns:
        True when an expression may start here, so the slash cannot be read with
        certainty as the division operator
    """
    if not previous:
        return True
    if previous in EXPRESSION_END:
        return False
    if previous.isalnum() or previous == "_":
        return _word_before(text, index) in REGEX_PREFIX_KEYWORDS
    if previous in "!?":
        return not _follows_postfix_mark(text, index)
    return True


def _follows_postfix_mark(text: str, index: int) -> bool:
    """Report whether a slash follows a postfix `!` or `?`, as in `total! / 2`.

    Args:
        text: file content
        index: offset of the slash

    Returns:
        True when the marks in front of the slash sit directly on an operand, so
        they end an expression and the slash is the division operator
    """
    cursor = index - 1
    while cursor >= 0 and text[cursor] in " \t":
        cursor -= 1
    last_mark = cursor
    while cursor >= 0 and text[cursor] in "!?":
        cursor -= 1
    if cursor == last_mark or cursor < 0:
        return False
    operand = text[cursor]
    if operand in ")]}":
        return True
    if operand.isalnum() or operand == "_":
        return _word_before(text, cursor + 1) not in MARKED_KEYWORDS
    return False


def _line_comment(text: str, start: int, end: int, line: int) -> Comment:
    """Classify a slash line comment.

    Args:
        text: file content
        start: offset of the first slash
        end: offset one past the text, before the line ending
        line: zero based line number

    Returns:
        The comment, plain or other
    """
    body = text[start:end]
    doc = body.startswith("///") or body.startswith("//!")
    return Comment("other" if doc or MARK_LINE.match(body) else "plain", start, end, line, body)


def _scan_c(text: str, swift: bool) -> Scan:
    """Split a Swift, C, Objective C or header file into code and comments.

    Args:
        text: file content
        swift: True for a Swift file

    Returns:
        The masked content, the comments found and why the literals could not be
        scanned when that happened
    """
    masked = list(text)
    comments: list[Comment] = []
    spans: list[tuple[int, int]] = []
    size = len(text)
    index = 0
    line = 0
    previous = ""
    reason = ""
    while index < size:
        char = text[index]
        if char in " \t\r":
            index += 1
            continue
        if char == "\n":
            line += 1
            index += 1
            continue
        if text.startswith("//", index):
            end = text.find("\n", index)
            end = size if end < 0 else end
            if end > index and text[end - 1] == "\r":
                end -= 1
            comments.append(_line_comment(text, index, end, line))
            _blank(masked, index, end)
            index = end
            continue
        if text.startswith("/*", index):
            end = _block_end(text, index)
            last = line + text.count("\n", index, end)
            spans.append((line, last))
            line = last
            _blank(masked, index, end)
            index = end
            continue
        if char == '"':
            end = _string_end(text, index, 0, swift)
            if end is None:
                reason = "unterminated string literal"
                break
            last = line + text.count("\n", index, end)
            spans.append((line, last))
            line = last
            index = end
            previous = '"'
            continue
        if char == "#":
            end, literal = _hash_token_end(text, index, swift)
            if not literal:
                index = end
                previous = "#"
                continue
            if end is None:
                reason = "unterminated raw string or regex literal"
                break
            last = line + text.count("\n", index, end)
            spans.append((line, last))
            line = last
            index = end
            previous = '"'
            continue
        if char == "'":
            end = _char_end(text, index)
            if end is None:
                index += 1
                previous = "'"
                continue
            index = end
            previous = "'"
            continue
        if char == "/":
            if not swift or not _starts_bare_regex(text, index, previous):
                index += 1
                previous = "/"
                continue
            reason = "cannot scan a bare regex literal"
            break
        previous = char
        index += 1
    inside: set[int] = set()
    for first, last in spans:
        inside.update(range(first + 1, last + 1))
        inside.update(range(first, last))
    return Scan("".join(masked), comments, reason, frozenset(inside))


def _scan_python(text: str) -> Scan:
    """Split a Python file into code and comments with the standard tokenizer.

    Args:
        text: file content

    Returns:
        The masked content, the comments found and why the file could not be
        tokenized when that happened
    """
    masked = list(text)
    comments: list[Comment] = []
    starts = _line_starts(text)
    try:
        for token in tokenize.generate_tokens(io.StringIO(text).readline):
            if token.type != tokenize.COMMENT:
                continue
            row, column = token.start
            if row < 1 or row > len(starts):
                return Scan("".join(masked), comments, "cannot tokenize the file")
            body = token.string.rstrip("\r\n")
            start = starts[row - 1] + column
            end = start + len(body)
            if end > len(text):
                return Scan("".join(masked), comments, "cannot tokenize the file")
            kind = "shebang" if start == 0 and body.startswith("#!") else "plain"
            comments.append(Comment(kind, start, end, row - 1, body))
            _blank(masked, start, end)
    except (tokenize.TokenError, SyntaxError, ValueError):
        return Scan("".join(masked), comments, "cannot tokenize the file")
    return Scan("".join(masked), comments)


def _comment_text(comment: str, language: str) -> str:
    """Report the words of a comment without its marker and leading spaces.

    Args:
        comment: the comment text, marker included
        language: c, swift, shell or python

    Returns:
        The text that follows the marker
    """
    marker = 2 if language in ("c", "swift") else 1
    return comment[marker:].lstrip(" \t")


def _is_marker(char: str) -> bool:
    """Report whether a character stands in for a brand word.

    Args:
        char: one character

    Returns:
        True when the character is a brand marker
    """
    return MARKER_BASE <= ord(char) < MARKER_LIMIT


def _mark_brands(run: str) -> str:
    """Replace every brand word with one marker character.

    Args:
        run: one part of a file stem

    Returns:
        The run with the brand words marked
    """
    for index, word in enumerate(BRAND_WORDS):
        run = run.replace(word, chr(MARKER_BASE + index))
    return run


def _restore(word: str) -> str:
    """Replace brand markers with the word they stand for.

    Args:
        word: one word, possibly holding a marker

    Returns:
        The word with its brand spelling
    """
    restored = []
    for char in word:
        if _is_marker(char):
            restored.append(BRAND_WORDS[ord(char) - MARKER_BASE])
        else:
            restored.append(char)
    return "".join(restored)


def _word_spans(run: str) -> list[tuple[int, int]]:
    """Find the word borders of a run of letters, digits and markers.

    Args:
        run: one part of a file stem, without separators

    Returns:
        One start and end offset per word
    """
    spans: list[tuple[int, int]] = []
    index = 0
    size = len(run)
    while index < size:
        if _is_marker(run[index]):
            spans.append((index, index + 1))
            index += 1
            continue
        start = index
        if run[index].isupper():
            cursor = index + 1
            while cursor < size and run[cursor].isupper():
                cursor += 1
            if cursor < size and run[cursor].islower():
                if cursor - index > 1:
                    index = cursor - 1
                else:
                    index = cursor
                    while index < size and run[index].islower():
                        index += 1
            else:
                index = cursor
        else:
            index += 1
            while index < size and (run[index].islower() or run[index].isdigit()):
                index += 1
        while index < size and run[index].isdigit():
            index += 1
        spans.append((start, index))
    return spans


def _split_words(part: str) -> list[str]:
    """Split one part of a file stem at its separators and word borders.

    Args:
        part: a stem or a part of one, split at the plus signs already

    Returns:
        The words, with every brand word still standing as one marker
    """
    words: list[str] = []
    for run in re.split(r"[-_]", part):
        if not run:
            continue
        marked = _mark_brands(run)
        for start, end in _word_spans(marked):
            words.append(marked[start:end])
    return words


def _format_word(word: str) -> str:
    """Format one word of a header name.

    Args:
        word: one word of a file stem, possibly a brand marker

    Returns:
        The word as it appears in the header
    """
    if not word:
        return word
    if _is_marker(word[0]):
        return _restore(word)
    if word.isupper():
        return word
    return word[:1].upper() + word[1:].lower()


def header_name(stem: str, language: str) -> str:
    """Build the name that follows MODULE: or COMPONENT: in a header.

    Args:
        stem: the file name without its extension
        language: c, swift, shell or python

    Returns:
        The words of the stem, in capitals for shell
    """
    parts = [" ".join(_format_word(word) for word in _split_words(part)) for part in stem.split("+")]
    name = " + ".join(parts)
    return name.upper() if language == "shell" else name


def _header_lines(marker: str, label: str, page_name: str, newline: str) -> list[str]:
    """Build the three header lines.

    Args:
        marker: "//" or "#"
        label: MODULE or COMPONENT
        page_name: the name that follows the label
        newline: the line ending to use

    Returns:
        The three lines, each one ending with the newline
    """
    rule = marker + " " + RULE_CHAR * RULE_WIDTH + newline
    return [rule, f"{marker} {label}: {page_name}{newline}", rule]


def _has_header(lines: Sequence[str], offset: int, marker: str, label: str) -> bool:
    """Report whether the header already stands where it belongs.

    Args:
        lines: every line of the file
        offset: index of the first header line
        marker: "//" or "#"
        label: MODULE for C and Python, COMPONENT for shell

    Returns:
        True when the three header lines are in place
    """
    if len(lines) < offset + 3:
        return False
    first = lines[offset].rstrip("\r\n")
    middle = lines[offset + 1].rstrip("\r\n")
    last = lines[offset + 2].rstrip("\r\n")
    rule = marker + " " + RULE_CHAR * RULE_WIDTH
    if first != rule or last != rule:
        return False
    return middle.startswith(f"{marker} {label}: ")


def _insert_header(text: str, offset: int, header: Sequence[str], newline: str) -> str:
    """Insert the header lines in front of one line and keep every other byte.

    Args:
        text: file content
        offset: index of the first line the header stands above
        header: the header lines, empty when they are in place
        newline: the line ending the file uses

    Returns:
        The new content
    """
    if not header:
        return text
    lines = _split_lines(text)
    at_end = offset >= len(lines)
    if at_end:
        head = text
        rest = ""
    else:
        head = "".join(lines[:offset])
        rest = "".join(lines[offset:])
    if head and not head.endswith(("\n", "\r")):
        head += newline
    extra = list(header)
    if at_end and text and not text.endswith(("\n", "\r")):
        extra[-1] = extra[-1].rstrip("\r\n")
    return head + "".join(extra) + rest


def _python_header_offset(text: str) -> int:
    """Find the line the header goes in front of in a Python file.

    Args:
        text: file content

    Returns:
        The index of the first line the header stands above. It follows a
        shebang line and an encoding line when either is present; PEP 263 puts
        the encoding line on line 1 or line 2, and a line 2 declaration stands
        below a comment. A docstring is never stepped over.
    """
    lines = _split_lines(text)
    offset = 0
    if offset < len(lines) and lines[offset].startswith("#!"):
        offset += 1
    if offset < len(lines) and ENCODING_LINE.match(lines[offset].rstrip("\r\n")):
        return offset + 1
    if offset == 0 and len(lines) > 1 and lines[0].lstrip().startswith("#"):
        if ENCODING_LINE.match(lines[1].rstrip("\r\n")):
            return 2
    return offset


def _exempt_word(word: str) -> bool:
    """Report whether a first word keeps a comment out of the capital rule.

    Args:
        word: the first word of a comment

    Returns:
        True when the word is an identifier, a URL or a directive
    """
    if not word:
        return True
    if any(char.isdigit() for char in word):
        return True
    if any(char in IDENTIFIER_CHARS for char in word):
        return True
    if any(char.isupper() for char in word[1:]):
        return True
    lowered = word.lower()
    if lowered in DIRECTIVES:
        return True
    return lowered in URL_WORDS or lowered.startswith("www.")


def _code_names(code: str) -> frozenset[str]:
    """Collect the names the code of a file declares or calls.

    Args:
        code: the file content with every comment blanked

    Returns:
        Each function or type the code declares and each name it calls
        without a receiver, so `name(` or `name {`, without the control words,
        plus the Swift literals
    """
    names = {first or second for first, second in CODE_NAME.findall(code)}
    return frozenset(names - CONTROL_WORDS) | CODE_LITERALS


def _is_code_name(word: str, code_names: frozenset[str]) -> bool:
    """Report whether a first word names something in the code.

    Args:
        word: the first word of a comment
        code_names: the names of the file, from `_code_names`

    Returns:
        True for a subscript such as `scores[j]`, or a word the code declares
        or calls, with a trailing comma, full stop or colon ignored
    """
    if "[" in word:
        return True
    return word.rstrip(",.;:!?") in code_names


def _is_directive(word: str) -> bool:
    """Report whether a first word is a tool directive.

    Args:
        word: the first word of a comment

    Returns:
        True for a directive word, alone or with a colon suffix, such as
        `swiftlint:disable:this`, `noqa` or `type:`
    """
    lowered = word.lower()
    head, colon, _ = lowered.partition(":")
    return lowered in DIRECTIVES or head in DIRECTIVES or (bool(colon) and head + ":" in DIRECTIVES)


def _is_open_comment(line: str, language: str) -> bool:
    """Report whether a line ends a comment sentence that stays open.

    Args:
        line: one line, ending included or not
        language: c, swift or python

    Returns:
        True when the line is a plain line comment that does not end with a
        stop. A rule line ends with neither, so it continues a sentence too.
    """
    body = line.strip()
    if language in ("c", "swift"):
        if not body.startswith("//") or body.startswith("///") or body.startswith("//!"):
            return False
        if MARK_LINE.match(body):
            return False
    else:
        if not body.startswith("#") or body.startswith("#!"):
            return False
    text = _comment_text(body, language)
    return not text.rstrip().endswith((".", "!", "?", ":"))


def _needs_capital(
    comment: str,
    previous: str | None,
    language: str,
    code_names: frozenset[str] = frozenset(),
) -> bool:
    """Report whether the first letter of a comment must be capitalized.

    Args:
        comment: the comment text, marker included
        previous: the line above it, or None at the top of the file
        language: c, swift or python
        code_names: the names the code of the file declares or calls

    Returns:
        True when the comment starts with a lowercase letter and is not exempt
    """
    text = _comment_text(comment, language)
    if not text or not ("a" <= text[0] <= "z"):
        return False
    first = text.split()[0]
    if _exempt_word(first) or _is_code_name(first, code_names):
        return False
    if previous is not None and _is_open_comment(previous, language):
        return False
    return True


def _capitalize(comment: str, language: str) -> str:
    """Capitalize the first letter of a comment and change nothing else.

    Args:
        comment: the comment text, marker included
        language: c, swift, shell or python

    Returns:
        The comment with its first letter in capitals
    """
    marker = 2 if language in ("c", "swift") else 1
    rest = comment[marker:]
    text = rest.lstrip(" \t")
    if not text or not ("a" <= text[0] <= "z"):
        return comment
    head = comment[: marker + len(rest) - len(text)]
    return head + text[0].upper() + text[1:]


def _is_protected(comment: str, language: str) -> bool:
    """Report whether a comment must stay on the code line it follows.

    Args:
        comment: the comment text, marker included
        language: c, swift or python

    Returns:
        True when the comment holds an issue id or starts with a directive. A
        directive such as `swiftlint:disable:this` acts on the line it stands on
    """
    text = _comment_text(comment, language)
    if ISSUE_ID.search(text):
        return True
    return bool(text) and _is_directive(text.split()[0])


def plan_file(text: str, language: str, page_name: str, is_package: bool) -> Plan:
    """Compute the new content of one file.

    Args:
        text: file content as it was read
        language: c, swift, shell or python
        page_name: the name that goes into the header
        is_package: True for a Swift package manifest

    Returns:
        The plan, holding the new content and what the edit did
    """
    head = BOM if text.startswith(BOM) else ""
    plan = _plan_body(text[len(head) :], language, page_name, is_package)
    return replace(plan, text=head + plan.text)


def _plan_body(text: str, language: str, page_name: str, is_package: bool) -> Plan:
    """Compute the new content of one file, without its byte order mark.

    Args:
        text: file content without a leading byte order mark
        language: c, swift, shell or python
        page_name: the name that goes into the header
        is_package: True for a Swift package manifest

    Returns:
        The plan, holding the new content and what the edit did
    """
    lines = _split_lines(text)
    newline = _newline_style(text)
    if language == "shell":
        if not lines:
            return Plan(text, skip_reason="empty file")
        if not lines[0].startswith("#"):
            return Plan(text, skip_reason="line 1 is code")
        if _has_header(lines, 1, "#", "COMPONENT"):
            return Plan(text)
        header = _header_lines("#", "COMPONENT", page_name, newline)
        return Plan(_insert_header(text, 1, header, newline), header_added=1)
    if language == "python":
        marker, label = "#", "MODULE"
        offset = _python_header_offset(text)
        scan = _scan_python(text)
    else:
        marker, label = "//", "MODULE"
        offset = 1 if is_package else 0
        scan = _scan_c(text, language == "swift")
    header = (
        []
        if _has_header(lines, offset, marker, label)
        else _header_lines(marker, label, page_name, newline)
    )
    if scan.reason:
        return Plan(
            _insert_header(text, offset, header, newline),
            header_added=1 if header else 0,
            kept_reason=scan.reason,
        )
    plain = {comment.line: comment for comment in scan.comments if comment.kind == "plain"}
    code_names = _code_names(scan.masked)
    starts = _line_starts(text)
    out: list[str] = []
    previous: str | None = None
    capitalized = 0
    moved = 0
    kept: list[int] = []
    pending = bool(header)

    for number, raw in enumerate(lines):
        if pending and number == offset:
            out.extend(header)
            previous = out[-1]
            pending = False
        body, ending = _split_ending(raw)
        comment = plain.get(number)
        if comment is None:
            out.append(raw)
            previous = raw
            continue
        column = comment.start - starts[number]
        has_code = scan.masked[starts[number] : comment.start].strip() != ""
        if has_code and language == "python":
            kept.append(number + 1)
            out.append(raw)
            previous = raw
            continue
        if has_code:
            above_continues = previous is not None and previous.rstrip().endswith("\\")
            if above_continues or number in scan.inside or _is_protected(comment.text, language):
                kept.append(number + 1)
                if _needs_capital(comment.text, previous, language, code_names):
                    out.append(body[:column] + _capitalize(comment.text, language) + ending)
                    capitalized += 1
                    previous = out[-1]
                else:
                    out.append(raw)
                    previous = raw
                continue
            indent = body[: len(body) - len(body.lstrip(" \t"))]
            line_text = indent + comment.text
            if _needs_capital(comment.text, previous, language, code_names):
                line_text = indent + _capitalize(comment.text, language)
                capitalized += 1
            out.append(line_text + (ending or newline))
            out.append(body[:column].rstrip(" \t") + ending)
            moved += 1
            previous = out[-1]
            continue
        if _needs_capital(comment.text, previous, language, code_names):
            out.append(body[:column] + _capitalize(comment.text, language) + ending)
            capitalized += 1
            previous = out[-1]
            continue
        out.append(raw)
        previous = raw

    if pending:
        tail = list(header)
        if out and not out[-1].endswith(("\n", "\r")):
            out[-1] += newline
        if text and not text.endswith(("\n", "\r")):
            tail[-1] = tail[-1].rstrip("\r\n")
        out.extend(tail)

    return Plan(
        "".join(out),
        header_added=1 if header else 0,
        capitalized=capitalized,
        moved=moved,
        kept=tuple(kept),
    )


def _read(path: Path) -> str:
    """Read a file without touching its line endings.

    Args:
        path: file to read

    Returns:
        The content as it stands on disk, a byte order mark included
    """
    with open(path, "r", encoding="utf-8", newline="") as handle:
        return handle.read()


def _write(path: Path, text: str) -> None:
    """Write a file without translating its line endings.

    Args:
        path: file to write
        text: the new content
    """
    with open(path, "w", encoding="utf-8", newline="") as handle:
        handle.write(text)


def _load_exclusions(folder: Path) -> tuple[str, ...]:
    """Read the exclusion list that lies next to the tool.

    Args:
        folder: the folder holding the tool

    Returns:
        The entries, folders marked by a trailing slash

    Raises:
        OSError: when the list exists but cannot be read
        UnicodeError: when the list cannot be decoded
    """
    path = folder / "exclusions.txt"
    if not path.exists():
        return ()
    entries: list[str] = []
    for line in _read(path).splitlines():
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            entries.append(stripped)
    return tuple(entries)


def _app_suffix(relative: str) -> str:
    """Cut a path down to the part that starts at the app tree.

    Args:
        relative: path relative to the repository folder

    Returns:
        The suffix that starts at native/ or scripts/, else the whole path
    """
    for anchor in ("native/", "scripts/"):
        index = relative.find(anchor)
        if index >= 0:
            return relative[index:]
    return relative


def _is_excluded(relative: str, entries: Iterable[str]) -> bool:
    """Report whether a path is on the exclusion list.

    Args:
        relative: path relative to the repository folder
        entries: the entries of the exclusion list

    Returns:
        True when the path is an entry or lies in a listed folder
    """
    suffix = _app_suffix(relative.replace("\\", "/"))
    for entry in entries:
        if entry.endswith("/"):
            if suffix.startswith(entry):
                return True
        elif suffix == entry:
            return True
    return False


def _read_file_list(path: Path) -> list[str]:
    """Read the file list, one path per line.

    Args:
        path: the list to read

    Returns:
        The paths, without blank lines and comment lines
    """
    entries: list[str] = []
    for line in _read(path).splitlines():
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            entries.append(stripped)
    return entries


def _load_old_stems(path: Path) -> dict[str, str]:
    """Read a rename map and index the old stem of each file by its new path.

    Args:
        path: a JSON object from old path to new path

    Returns:
        The old file stem for every new path of the map

    Raises:
        OSError: when the map cannot be read
        ValueError: when the map is no JSON object of strings
    """
    with open(path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict) or not all(
        isinstance(old, str) and isinstance(new, str) for old, new in data.items()
    ):
        raise ValueError("not a JSON object of strings")
    return {
        posixpath.normpath(new.replace("\\", "/")): posixpath.splitext(
            posixpath.basename(old.replace("\\", "/"))
        )[0]
        for old, new in data.items()
    }


def _name_stem(relative: str, own_stem: str, old_stems: Mapping[str, str]) -> str:
    """Pick the stem the header name of a file is built from.

    Args:
        relative: path relative to the repository folder
        own_stem: the stem of the file as it is named now
        old_stems: the old stem for every new path of the rename map

    Returns:
        The old stem when the map holds the path, else the file's own stem
    """
    normalized = posixpath.normpath(relative.replace("\\", "/"))
    # The map is written from the app folder, and a list may start one folder
    # above it, so the path is tried whole and from the app tree on.
    for key in (normalized, _app_suffix(normalized)):
        if key in old_stems:
            return old_stems[key]
    return own_stem


def main(argv: Sequence[str] | None = None) -> int:
    """Apply the mechanical layer to the files of a list.

    Args:
        argv: the arguments, the command line when None

    Returns:
        0 on success, 1 when a listed file could not be read, 2 on bad input,
        when a listed path leaves the repo folder or when the exclusion list
        or the rename map cannot be read
    """
    parser = argparse.ArgumentParser(
        prog="apply_mechanical.py",
        description="Insert file headers and normalize comment case.",
    )
    parser.add_argument("--repo", required=True, type=Path, help="folder the paths are relative to")
    parser.add_argument("--files", required=True, type=Path, help="file with one path per line")
    parser.add_argument("--renames", type=Path, help="JSON map from old path to new path")
    parser.add_argument("--dry-run", action="store_true", help="report the same lines and write nothing")
    args = parser.parse_args(argv)

    repo: Path = args.repo
    if not repo.is_dir():
        print(f"error: {repo} is not a folder", file=sys.stderr)
        return 2
    try:
        listed = _read_file_list(args.files)
    except (OSError, UnicodeError) as error:
        print(f"error: cannot read {args.files}: {error}", file=sys.stderr)
        return 2

    try:
        exclusions = _load_exclusions(Path(__file__).resolve().parent)
    except (OSError, UnicodeError) as error:
        print(f"error: cannot read exclusions.txt: {error}", file=sys.stderr)
        return 2

    old_stems: dict[str, str] = {}
    if args.renames is not None:
        try:
            old_stems = _load_old_stems(args.renames)
        except (OSError, ValueError) as error:
            print(f"error: cannot read {args.renames}: {error}", file=sys.stderr)
            return 2

    # Check every path before the first write, so a bad list changes no file.
    resolved_repo = repo.resolve()
    outside = []
    for relative in listed:
        try:
            (repo / relative).resolve().relative_to(resolved_repo)
        except (OSError, ValueError):
            outside.append(relative)
    if outside:
        for relative in outside:
            print(f"error: {relative} is outside {repo}", file=sys.stderr)
        return 2

    changed = headers = capitalized = moved = skipped = 0
    failures = 0

    for relative in listed:
        target = repo / relative
        language = LANGUAGES.get(target.suffix.lower(), "")
        if not language:
            print(f"skipped {relative}: unknown extension")
            skipped += 1
            continue
        if _is_excluded(relative, exclusions):
            print(f"skipped {relative}: excluded")
            skipped += 1
            continue
        try:
            original = _read(target)
        except (OSError, UnicodeError):
            print(f"skipped {relative}: cannot read")
            skipped += 1
            failures += 1
            continue
        page_name = header_name(_name_stem(relative, target.stem, old_stems), language)
        plan = plan_file(original, language, page_name, target.name == "Package.swift")
        if plan.skip_reason:
            print(f"skipped {relative}: {plan.skip_reason}")
            skipped += 1
            continue
        if plan.kept_reason:
            print(f"kept {relative}: {plan.kept_reason}")
        for number in plan.kept:
            print(f"kept-trailing {relative}:{number}")
        if plan.text == original:
            continue
        if not args.dry_run:
            try:
                _write(target, plan.text)
            except (OSError, UnicodeError):
                print(f"skipped {relative}: cannot write")
                skipped += 1
                failures += 1
                continue
        if plan.header_added:
            print(f"header {relative}: {page_name}")
        changed += 1
        headers += plan.header_added
        capitalized += plan.capitalized
        moved += plan.moved

    print(
        f"changed={changed} headers={headers} capitalized={capitalized} "
        f"moved={moved} skipped={skipped}"
    )
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
