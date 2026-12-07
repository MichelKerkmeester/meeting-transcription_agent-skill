#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Mechanical Apply Tests
# ───────────────────────────────────────────────────────────────
"""Tests for apply_mechanical.py.

Usage: python3 -I -m unittest test_apply_mechanical.py
Output: one line per test, then OK or a failure report
"""

from __future__ import annotations

import contextlib
import io
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import apply_mechanical
import convention_check
import kebab_names

RULE = "\u2500" * 63
TOOL = Path(__file__).resolve().parent / "apply_mechanical.py"
CLEAN = "changed=0 headers=0 capitalized=0 moved=0 skipped=0"


def header(name: str, marker: str = "//", label: str = "MODULE") -> list[str]:
    """Build the three header lines of a fixture.

    Args:
        name: the name after the label
        marker: "//" or "#"
        label: MODULE or COMPONENT

    Returns:
        The three lines, each one ending with a newline
    """
    return [f"{marker} {RULE}\n", f"{marker} {label}: {name}\n", f"{marker} {RULE}\n"]


def crlf_header(name: str, marker: str = "//", label: str = "MODULE") -> list[str]:
    """Build the three header lines of a fixture with CRLF line ends.

    Args:
        name: the name after the label
        marker: "//" or "#"
        label: MODULE or COMPONENT

    Returns:
        The three lines, each one ending with CRLF
    """
    return [line[:-1] + "\r\n" for line in header(name, marker, label)]


def _skip_line(text: str, index: int) -> int:
    """Skip to the end of a comment line.

    Args:
        text: whole input
        index: offset inside the comment

    Returns:
        The offset of the newline, or the length of the input
    """
    end = text.find("\n", index)
    return len(text) if end < 0 else end


def _skip_block(text: str, index: int) -> int:
    """Skip a block comment, allowing nesting.

    Args:
        text: whole input
        index: offset of the opening slash

    Returns:
        The offset one past the closing slash
    """
    depth = 0
    while index < len(text):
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
    return len(text)


def _quoted(text: str, index: int) -> int:
    """Find the end of a quoted literal, single or triple quoted.

    Args:
        text: whole input
        index: offset of the opening quote

    Returns:
        The offset one past the closing quote
    """
    quote = text[index]
    if text.startswith(quote * 3, index):
        cursor = index + 3
        while cursor < len(text):
            if text[cursor] == "\\":
                cursor += 2
                continue
            if text.startswith(quote * 3, cursor):
                return cursor + 3
            cursor += 1
        return len(text)
    cursor = index + 1
    while cursor < len(text):
        if text[cursor] == "\\":
            cursor += 2
            continue
        if text[cursor] == quote:
            return cursor + 1
        if text[cursor] == "\n":
            return cursor
        cursor += 1
    return len(text)


def _hash_literal(text: str, index: int) -> int | None:
    """Find the end of a raw string or an extended regex literal.

    Args:
        text: whole input
        index: offset of the first hash

    Returns:
        The offset one past the literal, or None when nothing opens
    """
    cursor = index
    while cursor < len(text) and text[cursor] == "#":
        cursor += 1
    hashes = cursor - index
    if cursor < len(text) and text[cursor] == '"':
        triple = text.startswith('"""', cursor)
        opener = '"""' if triple else '"'
        marker = opener + "#" * hashes
        found = text.find(marker, cursor + len(opener))
        return len(text) if found < 0 else found + len(marker)
    if hashes == 1 and text.startswith("/", cursor):
        cursor += 1
        while cursor < len(text):
            if text[cursor] == "\\":
                cursor += 2
                continue
            if text.startswith("/#", cursor):
                return cursor + 2
            cursor += 1
        return len(text)
    return None


def logic_tokens(text: str, language: str) -> list[str]:
    """Split code into the token list that carries its logic.

    Comments and whitespace are dropped, and a string literal stays one whole
    token, so a moved or recased comment cannot change the list.

    Args:
        text: the file content
        language: c, shell or python

    Returns:
        The tokens of the code, in order
    """
    tokens: list[str] = []
    index = 0
    while index < len(text):
        char = text[index]
        if char.isspace():
            index += 1
            continue
        if language == "c":
            if text.startswith("//", index):
                index = _skip_line(text, index)
                continue
            if text.startswith("/*", index):
                index = _skip_block(text, index)
                continue
            if char == '"':
                end = _quoted(text, index)
                tokens.append(text[index:end])
                index = end
                continue
            if char == "#":
                end = _hash_literal(text, index)
                if end is not None:
                    tokens.append(text[index:end])
                    index = end
                    continue
        else:
            if char == "#":
                index = _skip_line(text, index)
                continue
            if char in "\"'":
                end = _quoted(text, index)
                tokens.append(text[index:end])
                index = end
                continue
        start = index
        while index < len(text):
            current = text[index]
            if current.isspace():
                break
            if language == "c":
                if text.startswith("//", index) or text.startswith("/*", index):
                    break
                if current in "\"'":
                    break
                if current == "#" and _hash_literal(text, index) is not None:
                    break
            else:
                if current == "#" or current in "\"'":
                    break
            index += 1
        if index == start:
            index += 1
        tokens.append(text[start:index])
    return tokens


class ApplyMechanicalTest(unittest.TestCase):
    """Fixture folder per test, one tool run per case."""

    def setUp(self) -> None:
        self.root = Path(tempfile.mkdtemp(prefix="apply-mechanical-"))
        self.addCleanup(shutil.rmtree, self.root, True)

    def write(self, relative: str, text: str) -> None:
        """Write one fixture file inside the temporary folder.

        Args:
            relative: path relative to the folder
            text: the content to write
        """
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="") as handle:
            handle.write(text)

    def read(self, relative: str) -> str:
        """Read one fixture file back from the temporary folder.

        Args:
            relative: path relative to the folder

        Returns:
            The content on disk, line endings untouched
        """
        with open(self.root / relative, "r", encoding="utf-8", newline="") as handle:
            return handle.read()

    def read_bytes(self, relative: str) -> bytes:
        """Read one fixture file as bytes.

        Args:
            relative: path relative to the folder

        Returns:
            The bytes on disk
        """
        return (self.root / relative).read_bytes()

    def file_list(self, files: list[str]) -> Path:
        """Write the file list of a run.

        Args:
            files: paths relative to the temporary folder

        Returns:
            The path of the list
        """
        list_path = self.root / "files.txt"
        list_path.write_text("\n".join(files) + "\n", encoding="utf-8")
        return list_path

    def run_tool(
        self, files: list[str], dry_run: bool = False, renames: Path | None = None
    ) -> tuple[int, list[str]]:
        """Run the tool on a file list.

        Args:
            files: paths relative to the temporary folder
            dry_run: whether to pass --dry-run
            renames: a rename map to pass with --renames, none when None

        Returns:
            The exit code and the output lines
        """
        arguments = ["--repo", str(self.root), "--files", str(self.file_list(files))]
        if renames is not None:
            arguments.extend(["--renames", str(renames)])
        if dry_run:
            arguments.append("--dry-run")
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = apply_mechanical.main(arguments)
        return code, output.getvalue().splitlines()

    def assert_summary(
        self,
        lines: list[str],
        changed: int,
        headers: int,
        capitalized: int,
        moved: int,
        skipped: int = 0,
    ) -> None:
        """Assert the last output line against the expected counters.

        Args:
            lines: the output lines
            changed: expected changed counter
            headers: expected headers counter
            capitalized: expected capitalized counter
            moved: expected moved counter
            skipped: expected skipped counter
        """
        expected = (
            f"changed={changed} headers={headers} capitalized={capitalized} "
            f"moved={moved} skipped={skipped}"
        )
        self.assertEqual(lines[-1], expected)

    def assert_no_move_report(self, lines: list[str], relative: str) -> None:
        """Assert that a file was not reported as kept-trailing.

        Args:
            lines: the output lines
            relative: the path the report would name
        """
        reported = [line for line in lines if line.startswith(f"kept-trailing {relative}:")]
        self.assertEqual(reported, [])

    def test_swift_header_inserted(self) -> None:
        """A Swift file gets the three line header above its first line."""
        self.write("CustomWordMatcher.swift", "import Foundation\n\nlet value = 1\n")

        code, lines = self.run_tool(["CustomWordMatcher.swift"])

        expected = (
            f"// {RULE}\n// MODULE: Custom Word Matcher\n// {RULE}\n"
            "import Foundation\n\nlet value = 1\n"
        )
        self.assertEqual(code, 0)
        self.assertEqual(self.read("CustomWordMatcher.swift"), expected)
        self.assertEqual(
            lines,
            [
                "header CustomWordMatcher.swift: Custom Word Matcher",
                "changed=1 headers=1 capitalized=0 moved=0 skipped=0",
            ],
        )
        self.assert_summary(lines, 1, 1, 0, 0)

    def test_swift_header_keeps_license_first_comment_below(self) -> None:
        """The license comment that stood on top follows the header unchanged."""
        text = "// Copyright 2024 The Authors.\n// All rights reserved.\n\nimport Foundation\n"
        self.write("LicenseHolder.swift", text)

        _, lines = self.run_tool(["LicenseHolder.swift"])

        expected = (
            f"// {RULE}\n// MODULE: License Holder\n// {RULE}\n"
            "// Copyright 2024 The Authors.\n// All rights reserved.\n\nimport Foundation\n"
        )
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("LicenseHolder.swift"), expected)

    def test_package_swift_header_below_tools_version(self) -> None:
        """Line 1 of a manifest stays and the header takes lines 2 to 4."""
        self.write("Package.swift", "// swift-tools-version: 5.9\nimport PackageDescription\n")

        _, lines = self.run_tool(["Package.swift"])

        expected = (
            "// swift-tools-version: 5.9\n"
            f"// {RULE}\n// MODULE: Package\n// {RULE}\n"
            "import PackageDescription\n"
        )
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("Package.swift"), expected)

    def test_shell_header_below_shebang(self) -> None:
        """Line 1 of a script stays and the header takes lines 2 to 4."""
        self.write("build_native_app.sh", "#!/usr/bin/env bash\nset -euo pipefail\n")

        _, lines = self.run_tool(["build_native_app.sh"])

        expected = (
            "#!/usr/bin/env bash\n"
            f"# {RULE}\n# COMPONENT: BUILD NATIVE APP\n# {RULE}\n"
            "set -euo pipefail\n"
        )
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("build_native_app.sh"), expected)

    def test_shell_without_hash_on_line_one_is_skipped(self) -> None:
        """A script whose line 1 is code is reported and left alone."""
        text = "set -euo pipefail\necho done\n"
        self.write("run_tests.sh", text)

        code, lines = self.run_tool(["run_tests.sh"])

        self.assertEqual(code, 0)
        self.assertIn("skipped run_tests.sh: line 1 is code", lines)
        self.assert_summary(lines, 0, 0, 0, 0, skipped=1)
        self.assertEqual(self.read("run_tests.sh"), text)

    def test_python_header_above_docstring(self) -> None:
        """The header goes first, after a shebang and an encoding line."""
        self.write("plain_module.py", '"""Module docstring."""\n\nvalue = 1\n')
        self.write(
            "tool_runner.py",
            '#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n"""Doc."""\n',
        )

        _, lines = self.run_tool(["plain_module.py", "tool_runner.py"])

        plain = f'# {RULE}\n# MODULE: Plain Module\n# {RULE}\n"""Module docstring."""\n\nvalue = 1\n'
        runner = (
            "#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n"
            f"# {RULE}\n# MODULE: Tool Runner\n# {RULE}\n"
            '"""Doc."""\n'
        )
        self.assert_summary(lines, 2, 2, 0, 0)
        self.assertEqual(self.read("plain_module.py"), plain)
        self.assertEqual(self.read("tool_runner.py"), runner)

    def test_python_header_follows_encoding_line_without_shebang(self) -> None:
        """An encoding line on line 2 keeps the header below it, as PEP 263 says."""
        self.write("encoded_module.py", "# a module note\n# -*- coding: utf-8 -*-\nvalue = 1\n")
        self.write("docstring_module.py", '"""Doc."""\n# -*- coding: utf-8 -*-\nvalue = 1\n')

        _, lines = self.run_tool(["encoded_module.py", "docstring_module.py"])

        encoded = (
            "# A module note\n# -*- coding: utf-8 -*-\n"
            + "".join(header("Encoded Module", marker="#"))
            + "value = 1\n"
        )
        docstring = (
            "".join(header("Docstring Module", marker="#"))
            + '"""Doc."""\n'
            + "# -*- coding: utf-8 -*-\n"
            + "value = 1\n"
        )
        self.assert_summary(lines, 2, 2, 1, 0)
        self.assertEqual(self.read("encoded_module.py"), encoded)
        self.assertEqual(self.read("docstring_module.py"), docstring)

    def test_lowercase_comment_is_capitalized(self) -> None:
        """Only the first letter of a lowercase comment changes."""
        body = [
            "import Foundation\n",
            "// the parser rejects empty input, see the caller\n",
            "let value = 1\n",
        ]
        self.write("Sample.swift", "".join(header("Sample") + body))

        _, lines = self.run_tool(["Sample.swift"])

        expected = "".join(
            header("Sample")
            + [
                "import Foundation\n",
                "// The parser rejects empty input, see the caller\n",
                "let value = 1\n",
            ]
        )
        self.assert_summary(lines, 1, 0, 1, 0)
        self.assertEqual(self.read("Sample.swift"), expected)

    def test_capital_rule_exemptions(self) -> None:
        """Every exemption of the capital rule keeps the comment as it stands."""
        cases = {
            "digit": "// 2 unrelated halves",
            "underscore": "// foo_bar is a helper",
            "dot": "// app.state survives a restart",
            "paren": "// parse(text) rejects empty input",
            "colon": "// type: ignore",
            "equals": "// key=value wins",
            "slash": "// path/to/file is relative",
            "inner-capital": "// camelCase stays",
            "http": "// http requests time out",
            "https": "// https requests time out",
            "www": "// www.example.com is the host",
            "swiftlint": "// swiftlint disable next",
            "swift-tools-version": "// swift-tools-version 5.9",
            "sourcery": "// sourcery generated this",
            "swiftformat": "// swiftformat off",
            "periphery": "// periphery ignore",
            "nolint": "// nolint keep",
            "shellcheck": "// shellcheck source=lib.sh",
            "pylint": "// pylint disable",
            "noqa": "// noqa",
            "fmt": "// fmt: off",
            "pragma": "// pragma mark",
            "eslint": "// eslint disable",
        }
        for name, comment in cases.items():
            with self.subTest(exemption=name):
                relative = f"Case{name.title().replace('-', '')}.swift"
                self.write(
                    relative,
                    "".join(header("Case") + ["let value = 1\n", comment + "\n"]),
                )
                _, lines = self.run_tool([relative])
                self.assert_summary(lines, 0, 0, 0, 0)
                self.assertIn(comment + "\n", self.read(relative))

    def test_code_name_keeps_its_spelling(self) -> None:
        """A first word the code declares or calls, a literal or a subscript stays."""
        cases = {
            "Declared": ("func accept() {}\n", "// accept can update anchors"),
            "Called": ("autoreleasepool {\n}\n", "// autoreleasepool keeps memory flat"),
            "Literal": ("let value: Int? = nil\n", "// nil means all meetings"),
            "Subscript": ("let scores = [1]\n", "// scores[j] is the longest match"),
        }
        for name, (code, comment) in cases.items():
            with self.subTest(case=name):
                relative = f"Code{name}.swift"
                self.write(relative, "".join(header("Code") + [code, comment + "\n"]))
                _, lines = self.run_tool([relative])
                self.assert_summary(lines, 0, 0, 0, 0)
                self.assertIn(comment + "\n", self.read(relative))

    def test_word_only_in_a_comment_is_capitalized(self) -> None:
        """A word that a comment calls is no code name, nor is a control word."""
        body = [
            "let start = 1\n",
            "// see accept(x) below.\n",
            "if true {\n",
            "}\n",
            "// accept the rest.\n",
            "// if the input is empty, stop\n",
        ]
        self.write("Prose.swift", "".join(header("Prose") + body))
        _, lines = self.run_tool(["Prose.swift"])
        self.assert_summary(lines, 1, 0, 3, 0)
        text = self.read("Prose.swift")
        self.assertIn("// Accept the rest.\n", text)
        self.assertIn("// If the input is empty, stop\n", text)

    def test_code_name_values_equal_the_checker(self) -> None:
        """The tool and the checker exempt the same code names."""
        self.assertEqual(apply_mechanical.CODE_LITERALS, convention_check.CODE_LITERALS)
        self.assertEqual(apply_mechanical.CONTROL_WORDS, convention_check.CONTROL_WORDS)
        self.assertEqual(apply_mechanical.CODE_NAME.pattern, convention_check.CODE_NAME.pattern)

    def test_capital_rule_continuation(self) -> None:
        """A comment that continues the sentence above stays lowercase."""
        closed = "".join(
            header("Closed")
            + [
                "import Foundation\n",
                "// the parser rejects empty input.\n",
                "// second sentence starts here\n",
            ]
        )
        open_sentence = "".join(
            header("Open")
            + [
                "import Foundation\n",
                "// the parser rejects empty input, so\n",
                "// this line continues the sentence\n",
            ]
        )
        self.write("Closed.swift", closed)
        self.write("Open.swift", open_sentence)

        _, lines = self.run_tool(["Closed.swift", "Open.swift"])

        self.assert_summary(lines, 2, 0, 3, 0)
        self.assertIn("// Second sentence starts here\n", self.read("Closed.swift"))
        self.assertIn("// this line continues the sentence\n", self.read("Open.swift"))

    def test_comment_after_non_alphanumeric_comment_stays(self) -> None:
        """A plain comment that opens a sentence exempts the line below it."""
        self.write(
            "Paren.swift",
            "".join(
                header("Paren")
                + [
                    "let value = 1\n",
                    "// (see below\n",
                    "// this continues it\n",
                ]
            ),
        )

        _, lines = self.run_tool(["Paren.swift"])

        self.assert_summary(lines, 0, 0, 0, 0)
        content = self.read("Paren.swift")
        self.assertIn("// (see below\n", content)
        self.assertIn("// this continues it\n", content)

    def test_first_comment_below_an_inserted_header_stays(self) -> None:
        """The rule line above a comment exempts it, as section 3 counts it."""
        self.write("Sample.swift", "// lower note\nlet value = 1\n")

        _, lines = self.run_tool(["Sample.swift"])

        expected = "".join(header("Sample") + ["// lower note\n", "let value = 1\n"])
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("Sample.swift"), expected)

    def test_trailing_comment_moved_with_code_indent(self) -> None:
        """A trailing comment moves above the code line at the same indent."""
        text = "".join(
            header("Mover")
            + [
                "func run() {\n",
                "        let value = compute() // The result is cached.\n",
                "}\n",
            ]
        )
        self.write("Mover.swift", text)
        before = logic_tokens(text, "c")

        _, lines = self.run_tool(["Mover.swift"])

        after = self.read("Mover.swift")
        expected = "".join(
            header("Mover")
            + [
                "func run() {\n",
                "        // The result is cached.\n",
                "        let value = compute()\n",
                "}\n",
            ]
        )
        self.assert_summary(lines, 1, 0, 0, 1)
        self.assertEqual(after, expected)
        self.assertEqual(logic_tokens(after, "c"), before)

    def test_trailing_comment_is_capitalized_when_it_moves(self) -> None:
        """A moved comment follows the capital rule in its new place."""
        text = "".join(
            header("Mover")
            + [
                "func run() {\n",
                "    let value = compute() // the result is cached\n",
                "}\n",
            ]
        )
        self.write("Mover.swift", text)

        _, lines = self.run_tool(["Mover.swift"])

        expected = "".join(
            header("Mover")
            + [
                "func run() {\n",
                "    // The result is cached\n",
                "    let value = compute()\n",
                "}\n",
            ]
        )
        self.assert_summary(lines, 1, 0, 1, 1)
        self.assertEqual(self.read("Mover.swift"), expected)

    def test_trailing_comment_stays_in_shell_and_python(self) -> None:
        """A shell line is never touched and a Python code line is never touched."""
        shell = (
            "#!/usr/bin/env bash\n"
            + "".join(header("Keep", marker="#", label="COMPONENT"))
            + "echo hi # the greeting\n"
        )
        python = "".join(header("Keep", marker="#") + ["value = 1  # the value\n"])
        self.write("keep.sh", shell)
        self.write("keep.py", python)

        _, lines = self.run_tool(["keep.sh", "keep.py"])

        self.assert_no_move_report(lines, "keep.sh")
        self.assertIn("kept-trailing keep.py:4", lines)
        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("keep.sh"), shell)
        self.assertEqual(self.read("keep.py"), python)

    def test_double_slash_inside_string_stays(self) -> None:
        """A // inside a string is part of the string and never a comment."""
        text = "".join(
            header("Url") + ['let url = "https://example.com/items"\n', 'let label = "a // b"\n']
        )
        self.write("Url.swift", text)

        _, lines = self.run_tool(["Url.swift"])

        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("Url.swift"), text)

    def test_comment_after_string_is_found(self) -> None:
        """The comment after a string is still moved, and the string survives."""
        text = "".join(
            header("Url")
            + ['let url = "https://example.com/items" // The public host.\n']
        )
        self.write("Url.swift", text)

        _, lines = self.run_tool(["Url.swift"])

        expected = "".join(
            header("Url")
            + [
                "// The public host.\n",
                'let url = "https://example.com/items"\n',
            ]
        )
        self.assert_summary(lines, 1, 0, 0, 1)
        self.assertEqual(self.read("Url.swift"), expected)

    def test_multi_line_string_keeps_comment_text(self) -> None:
        """A // inside a multi-line string is text, not a comment."""
        text = "".join(
            header("Text")
            + [
                'let body = """\n',
                "line one // not a comment\n",
                "// still text\n",
                '"""\n',
            ]
        )
        self.write("Text.swift", text)

        _, lines = self.run_tool(["Text.swift"])

        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("Text.swift"), text)

    def test_trailing_comment_on_multi_line_string_line_stays(self) -> None:
        """A comment after the closing quotes never moves into the string."""
        text = "".join(
            header("Text")
            + [
                'let s = """\n',
                "text\n",
                '""" // note\n',
                "let value = 1\n",
            ]
        )
        self.write("Text.swift", text)

        _, lines = self.run_tool(["Text.swift"])

        expected = "".join(
            header("Text")
            + [
                'let s = """\n',
                "text\n",
                '""" // Note\n',
                "let value = 1\n",
            ]
        )
        self.assertIn("kept-trailing Text.swift:6", lines)
        self.assert_summary(lines, 1, 0, 1, 0)
        self.assertEqual(self.read("Text.swift"), expected)
        self.assertNotIn('text\n// Note\n"""', self.read("Text.swift"))

    def test_trailing_comment_after_block_comment_end_stays(self) -> None:
        """A trailing comment after a block comment end never moves into it."""
        text = "".join(header("Block") + ["/* start\n", "   end */ int a = 1; // note\n"])
        self.write("Block.swift", text)

        _, lines = self.run_tool(["Block.swift"])

        expected = "".join(
            header("Block") + ["/* start\n", "   end */ int a = 1; // Note\n"]
        )
        self.assertIn("kept-trailing Block.swift:5", lines)
        self.assert_summary(lines, 1, 0, 1, 0)
        self.assertEqual(self.read("Block.swift"), expected)

    def test_trailing_comment_after_continued_string_stays(self) -> None:
        """A C string that continues with a backslash hides its own line end."""
        text = "".join(
            header("Cont") + ['char *s = "a \\\n', 'b"; // note\n']
        )
        self.write("Cont.c", text)

        _, lines = self.run_tool(["Cont.c"])

        expected = "".join(
            header("Cont") + ['char *s = "a \\\n', 'b"; // Note\n']
        )
        self.assertIn("kept-trailing Cont.c:5", lines)
        self.assert_summary(lines, 1, 0, 1, 0)
        self.assertEqual(self.read("Cont.c"), expected)

    def test_swift_interpolation_is_one_token(self) -> None:
        """A string inside an interpolation never opens a comment."""
        text = "".join(
            header("Interp")
            + [
                'let s = "\\(foo("a // b"))"\n',
                'let t = "\\(url("https://host"))"\n',
                'let u = "\\(foo("a // b"))" // note\n',
            ]
        )
        self.write("Interp.swift", text)

        _, lines = self.run_tool(["Interp.swift"])

        expected = "".join(
            header("Interp")
            + [
                'let s = "\\(foo("a // b"))"\n',
                'let t = "\\(url("https://host"))"\n',
                "// Note\n",
                'let u = "\\(foo("a // b"))"\n',
            ]
        )
        self.assert_summary(lines, 1, 0, 1, 1)
        self.assertEqual(self.read("Interp.swift"), expected)

    def test_swift_raw_strings_regex_and_escapes_are_whole(self) -> None:
        """Raw strings, extended regex literals and escapes stay one token."""
        text = "".join(
            header("Raw")
            + [
                'let a = #"a // b"#\n',
                'let b = ##"x "# y"##\n',
                "let c = #/a//b/#\n",
                'let d = #/"[^"]*"/#\n',
                'let e = "C:\\\\path\\\\"\n',
                'let f = "a\\"b"\n',
            ]
        )
        self.write("Raw.swift", text)

        _, lines = self.run_tool(["Raw.swift"])

        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("Raw.swift"), text)

    def test_bare_regex_leaves_the_comments_alone(self) -> None:
        """A bare regex literal is never scanned, so only the header is inserted."""
        with_header = "".join(
            header("Regexp") + ['let q = /"[^"]*"/ // note\n', "let value = 1\n"]
        )
        swallowing = "".join(header("Deep") + ["let r = /a/*b/ // note\n", "// lower note\n"])
        self.write("Regexp.swift", with_header)
        self.write("Deep.swift", swallowing)

        _, lines = self.run_tool(["Regexp.swift", "Deep.swift"])

        self.assertIn("kept Regexp.swift: cannot scan a bare regex literal", lines)
        self.assertIn("kept Deep.swift: cannot scan a bare regex literal", lines)
        self.assert_no_move_report(lines, "Regexp.swift")
        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("Regexp.swift"), with_header)
        self.assertEqual(self.read("Deep.swift"), swallowing)

    def test_bare_regex_still_gets_the_header(self) -> None:
        """A file the scanner cannot read takes the header and nothing else."""
        text = 'let q = /"[^"]*"/ // note\n// lower note\n'
        self.write("Bare.swift", text)

        _, lines = self.run_tool(["Bare.swift"])

        expected = "".join(header("Bare") + [text])
        self.assertIn("kept Bare.swift: cannot scan a bare regex literal", lines)
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("Bare.swift"), expected)

    def test_shell_comment_inside_string_stays(self) -> None:
        """A shell script gets the header and its comments are never edited."""
        text = "".join(
            [
                "#!/bin/bash\n",
                'echo "line one\n',
                "# not a comment\n",
                'line two"\n',
                "# lower note\n",
            ]
        )
        self.write("strings.sh", text)

        _, lines = self.run_tool(["strings.sh"])

        expected = "".join(
            [
                "#!/bin/bash\n",
                f"# {RULE}\n",
                "# COMPONENT: STRINGS\n",
                f"# {RULE}\n",
                'echo "line one\n',
                "# not a comment\n",
                'line two"\n',
                "# lower note\n",
            ]
        )
        self.assert_no_move_report(lines, "strings.sh")
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("strings.sh"), expected)

    def test_shell_heredoc_and_shift_are_never_read(self) -> None:
        """A quoted heredoc delimiter, a dashed one and << are left alone."""
        text = "".join(
            [
                "#!/bin/bash\n",
                "cat <<\\EOF\n",
                "# not a comment\n",
                "EOF\n",
                "cat <<E-O-F\n",
                "# still not a comment\n",
                "E-O-F\n",
                "x=$(( a << b ))\n",
                "# lower note\n",
            ]
        )
        self.write("build_heredoc.sh", text)

        _, lines = self.run_tool(["build_heredoc.sh"])

        expected = "".join(
            [
                "#!/bin/bash\n",
                f"# {RULE}\n",
                "# COMPONENT: BUILD HEREDOC\n",
                f"# {RULE}\n",
                "cat <<\\EOF\n",
                "# not a comment\n",
                "EOF\n",
                "cat <<E-O-F\n",
                "# still not a comment\n",
                "E-O-F\n",
                "x=$(( a << b ))\n",
                "# lower note\n",
            ]
        )
        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertEqual(self.read("build_heredoc.sh"), expected)

    def test_python_fstring_hash_is_not_a_comment(self) -> None:
        """A hash inside a nested string of an f-string is not a comment."""
        text = "".join(header("Nested", marker="#") + ['x = f"{d["a # b"]}"\n', "y = 1\n"])
        self.write("Nested.py", text)

        _, lines = self.run_tool(["Nested.py"])

        self.assert_summary(lines, 0, 0, 0, 0)
        self.assertEqual(self.read("Nested.py"), text)

    def test_python_line_with_code_is_never_touched(self) -> None:
        """Only a whole line comment changes in Python, never a code line."""
        text = "".join(
            header("Keep", marker="#")
            + ["value = 1  # the value\n", "\n", "# lower note\n"]
        )
        self.write("Keep.py", text)

        _, lines = self.run_tool(["Keep.py"])

        expected = "".join(
            header("Keep", marker="#")
            + ["value = 1  # the value\n", "\n", "# Lower note\n"]
        )
        self.assertIn("kept-trailing Keep.py:4", lines)
        self.assert_summary(lines, 1, 0, 1, 0)
        self.assertEqual(self.read("Keep.py"), expected)

    def test_byte_order_mark_stays_first(self) -> None:
        """A byte order mark keeps the first bytes and the shebang stays line 1."""
        text = "\ufeff#!/usr/bin/env python3\n" '"""Doc."""\n' "# lower note\n"
        self.write("marked_module.py", text)

        _, lines = self.run_tool(["marked_module.py"])

        expected = (
            "\ufeff#!/usr/bin/env python3\n"
            + "".join(header("Marked Module", marker="#"))
            + '"""Doc."""\n'
            + "# Lower note\n"
        )
        self.assert_summary(lines, 1, 1, 1, 0)
        self.assertEqual(self.read("marked_module.py"), expected)
        self.assertTrue(self.read_bytes("marked_module.py").startswith(b"\xef\xbb\xbf"))

    def test_crlf_line_endings_are_kept(self) -> None:
        """Every line end stays CRLF and no comment lands inside a string."""
        text = (
            'let s = """\r\n'
            "text\r\n"
            '""" // note\r\n'
            "\r\n"
            "let value = compute() // the result.\r\n"
        )
        self.write("Crlf.swift", text)

        _, lines = self.run_tool(["Crlf.swift"])

        expected = (
            "".join(crlf_header("Crlf"))
            + 'let s = """\r\n'
            + "text\r\n"
            + '""" // Note\r\n'
            + "\r\n"
            + "// The result.\r\n"
            + "let value = compute()\r\n"
        )
        after = self.read("Crlf.swift")
        self.assertIn("kept-trailing Crlf.swift:3", lines)
        self.assert_summary(lines, 1, 1, 2, 1)
        self.assertEqual(after, expected)
        self.assertNotIn("\n", after.replace("\r\n", ""))

    def test_header_into_a_file_without_a_final_newline(self) -> None:
        """A file without a final newline still has none after the header."""
        self.write("Last.swift", "import Foundation")
        self.write("last_module.py", '"""Doc."""')
        self.write("last_script.sh", "#!/bin/bash")

        _, lines = self.run_tool(["Last.swift", "last_module.py", "last_script.sh"])

        swift = "".join(header("Last")) + "import Foundation"
        python = "".join(header("Last Module", marker="#")) + '"""Doc."""'
        shell = (
            "#!/bin/bash\n"
            + "".join(header("LAST SCRIPT", marker="#", label="COMPONENT")).rstrip("\n")
        )
        self.assert_summary(lines, 3, 3, 0, 0)
        self.assertEqual(self.read("Last.swift"), swift)
        self.assertEqual(self.read("last_module.py"), python)
        self.assertEqual(self.read("last_script.sh"), shell)
        self.assertFalse(self.read("last_script.sh").endswith("\n"))

    def test_header_name_keeps_brand_words(self) -> None:
        """A brand word keeps its spelling and a plus keeps its own spaces."""
        cases = {
            "ICloudSyncCallbackDeadlineTests": "ICloud Sync Callback Deadline Tests",
            "ChatGPTCodexTransportTests": "ChatGPT Codex Transport Tests",
            "BodhanCoreML": "Bodhan CoreML",
            "OpenAIAPISettings": "OpenAI API Settings",
            "Gemma4LiteRTBackend": "Gemma4 LiteRT Backend",
            "Qwen3RoPE": "Qwen3 RoPE",
            "IPhoneBridgeCard": "IPhone Bridge Card",
            "QoLTests": "QoL Tests",
            "MuesliCLITests": "Muesli CLI Tests",
            "MuesliController+DictationFormatting": "Muesli Controller + Dictation Formatting",
            "custom_word_matcher": "Custom Word Matcher",
            "muesli-cli-tests": "Muesli Cli Tests",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(apply_mechanical.header_name(stem, "c"), expected)

    def test_brand_words_equal_the_renaming_tool(self) -> None:
        """The header names and the file names split at the same brand words."""
        self.assertEqual(apply_mechanical.BRAND_WORDS, kebab_names.BRAND_WORDS)

    def test_renames_gives_the_name_of_the_old_stem(self) -> None:
        """A mapped file takes its header name from the stem it had before."""
        self.write("native/App/ai-message.swift", "import Foundation\n")
        self.write("native/App/custom-word-matcher.swift", "import Foundation\n")
        self.write("native/App/muesli-cli-tests.swift", "import Foundation\n")
        renames = self.root / "renames.json"
        renames.write_text(
            '{"native/App/AIMessage.swift": "native/App/ai-message.swift",'
            ' "native/App/CustomWordMatcher.swift": "native/App/custom-word-matcher.swift"}',
            encoding="utf-8",
        )
        files = [
            "native/App/ai-message.swift",
            "native/App/custom-word-matcher.swift",
            "native/App/muesli-cli-tests.swift",
        ]

        code, lines = self.run_tool(files, renames=renames)

        self.assertEqual(code, 0)
        self.assertEqual(
            lines,
            [
                "header native/App/ai-message.swift: AI Message",
                "header native/App/custom-word-matcher.swift: Custom Word Matcher",
                "header native/App/muesli-cli-tests.swift: Muesli Cli Tests",
                "changed=3 headers=3 capitalized=0 moved=0 skipped=0",
            ],
        )
        self.assertEqual(
            self.read("native/App/ai-message.swift"),
            "".join(header("AI Message")) + "import Foundation\n",
        )
        self.assertEqual(
            self.read("native/App/muesli-cli-tests.swift"),
            "".join(header("Muesli Cli Tests")) + "import Foundation\n",
        )

    def test_renames_reads_a_path_from_the_app_tree_on(self) -> None:
        """A list that starts one folder above the app still finds its map entry."""
        self.write("muesli-app/native/App/ai-message.swift", "import Foundation\n")
        renames = self.root / "renames.json"
        renames.write_text(
            '{"native/App/AIMessage.swift": "native/App/ai-message.swift"}',
            encoding="utf-8",
        )

        _, lines = self.run_tool(["muesli-app/native/App/ai-message.swift"], renames=renames)

        self.assertEqual(lines[0], "header muesli-app/native/App/ai-message.swift: AI Message")

    def test_unusable_renames_stops_the_run(self) -> None:
        """A rename map that cannot be used fails the run before any write."""
        self.write("Sample.swift", "import Foundation\n")
        list_path = self.file_list(["Sample.swift"])
        renames = self.root / "renames.json"
        for content in ("{ not json", '["a list"]', '{"Old.swift": 1}', None):
            with self.subTest(content=content):
                if content is None:
                    renames.unlink()
                else:
                    renames.write_text(content, encoding="utf-8")
                errors = io.StringIO()
                with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
                    code = apply_mechanical.main(
                        ["--repo", str(self.root), "--files", str(list_path), "--renames", str(renames)]
                    )

                self.assertEqual(code, 2)
                self.assertIn("renames.json", errors.getvalue())
                self.assertEqual(self.read("Sample.swift"), "import Foundation\n")

    def test_trailing_comment_on_last_line_without_newline(self) -> None:
        """A moved comment never merges with a last line that has no newline."""
        self.write("Last.swift", "".join(header("Last") + ["let value = compute() // The result."]))

        _, lines = self.run_tool(["Last.swift"])

        expected = "".join(header("Last") + ["// The result.\n", "let value = compute()"])
        self.assert_summary(lines, 1, 0, 0, 1)
        self.assertEqual(self.read("Last.swift"), expected)

    def test_doc_mark_block_and_issue_comments_untouched(self) -> None:
        """Doc comments, MARK lines and block comments stay byte for byte."""
        body = [
            "/// a doc comment that starts lowercase\n",
            "//! a doc comment that starts lowercase\n",
            "// MARK: - helpers\n",
            "/* a block comment that starts lowercase\n",
            "   and continues lowercase */\n",
            "let value = 1 // see #1234 for the reason\n",
            "// see PR 45 and issue 12\n",
        ]
        self.write("Quiet.swift", "".join(header("Quiet") + body))

        _, lines = self.run_tool(["Quiet.swift"])

        self.assertIn("kept-trailing Quiet.swift:9", lines)
        self.assert_summary(lines, 1, 0, 2, 0)
        content = self.read("Quiet.swift")
        self.assertIn("/// a doc comment that starts lowercase\n", content)
        self.assertIn("//! a doc comment that starts lowercase\n", content)
        self.assertIn("/* a block comment that starts lowercase\n", content)
        self.assertIn("// MARK: - helpers\n", content)
        self.assertIn("let value = 1 // See #1234 for the reason\n", content)
        self.assertIn("// See PR 45 and issue 12\n", content)

    def test_excluded_path_is_skipped(self) -> None:
        """A path of the exclusion list is reported and left alone."""
        text = "import Foundation\n"
        self.write(
            "native/muesli-native/sources/muesli-core/qwen3-asr/Vendored.swift",
            text,
        )

        _, lines = self.run_tool(["native/muesli-native/sources/muesli-core/qwen3-asr/Vendored.swift"])

        self.assertIn(
            "skipped native/muesli-native/sources/muesli-core/qwen3-asr/Vendored.swift: excluded",
            lines,
        )
        self.assert_summary(lines, 0, 0, 0, 0, skipped=1)
        self.assertEqual(
            self.read("native/muesli-native/sources/muesli-core/qwen3-asr/Vendored.swift"), text
        )

    def test_unreadable_exclusions_file_stops_before_any_edit(self) -> None:
        """An exclusion list that cannot be read exits 2 and writes nothing."""
        text = "// lower note\nlet value = 1\n"
        self.write("Sample.swift", text)
        tool_folder = self.root / "tool"
        tool_folder.mkdir()
        (tool_folder / "exclusions.txt").write_bytes(b"\xff\xfe#\n")
        list_path = self.file_list(["Sample.swift"])

        errors = io.StringIO()
        with mock.patch.object(
            apply_mechanical, "__file__", str(tool_folder / "apply_mechanical.py")
        ):
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
                code = apply_mechanical.main(
                    ["--repo", str(self.root), "--files", str(list_path)]
                )

        self.assertEqual(code, 2)
        self.assertIn("exclusions.txt", errors.getvalue())
        self.assertEqual(self.read("Sample.swift"), text)

    def test_dry_run_writes_nothing(self) -> None:
        """--dry-run prints the counters of the real run and writes nothing."""
        text = "// the parser rejects empty input\nlet value = 1\n"
        self.write("Sample.swift", text)

        _, dry_lines = self.run_tool(["Sample.swift"], dry_run=True)

        self.assertEqual(self.read("Sample.swift"), text)
        self.assert_summary(dry_lines, 1, 1, 0, 0)

        _, real_lines = self.run_tool(["Sample.swift"])

        self.assertEqual(real_lines, dry_lines)
        self.assertNotEqual(self.read("Sample.swift"), text)

    def test_second_run_changes_nothing(self) -> None:
        """A second run reports zeros and leaves every byte alone."""
        fixtures = {
            "Sample.swift": (
                "import Foundation\n"
                "\n"
                "let value = 1 // the result is cached.\n"
            ),
            "Package.swift": "// swift-tools-version: 5.9\nimport PackageDescription\n",
            "build_app.sh": (
                "#!/usr/bin/env bash\n"
                "# lowercase note\n"
                "echo hi # the greeting\n"
                "set -euo pipefail\n"
            ),
            "tool.py": (
                "#!/usr/bin/env python3\n"
                '"""Doc."""\n'
                "\n"
                "value = 1\n"
                "# first sentence here.\n"
                "# second sentence starts\n"
            ),
            "Exempt.swift": (
                "import Foundation\n"
                "\n"
                "// a sentence without the stop\n"
                "let value = 2 // lower note\n"
            ),
        }
        for relative, text in fixtures.items():
            self.write(relative, text)

        _, first = self.run_tool(list(fixtures))
        after_first = {relative: self.read(relative) for relative in fixtures}
        for relative, text in fixtures.items():
            self.assertNotEqual(after_first[relative], text)

        _, second = self.run_tool(list(fixtures))

        self.assertEqual(second[-1], CLEAN)
        self.assertEqual(first[-1], "changed=5 headers=5 capitalized=4 moved=2 skipped=0")
        for relative in fixtures:
            self.assertEqual(self.read(relative), after_first[relative])
        self.assertIn("// lower note\nlet value = 2", self.read("Exempt.swift"))

    def test_output_passes_logic_diff(self) -> None:
        """The token list is equal before and after, so no logic changed."""
        fixtures = {
            "Sample.swift": (
                'let text = """\n'
                "// inside a string\n"
                '"""\n'
                'let url = "https://example.com/items" // The host.\n'
                "// lowercase comment\n"
                "func run() { let value = 1 } // trailing note\n"
            ),
            "Package.swift": (
                "// swift-tools-version: 5.9\n"
                "import PackageDescription\n"
                'let label = "a // b"\n'
            ),
            "build_app.sh": (
                "#!/usr/bin/env bash\n"
                "# lowercase comment\n"
                'echo "# not a comment" # trailing note\n'
            ),
            "tool.py": (
                "#!/usr/bin/env python3\n"
                '"""Doc # with a hash."""\n'
                "value = 1  # trailing note\n"
                "# lowercase comment\n"
            ),
        }
        languages = {
            ".swift": "c",
            ".sh": "shell",
            ".py": "python",
        }
        for relative, text in fixtures.items():
            with self.subTest(path=relative):
                self.write(relative, text)
                before = logic_tokens(text, languages[Path(relative).suffix])

                self.run_tool([relative])

                after = self.read(relative)
                self.assertNotEqual(after, text)
                self.assertEqual(logic_tokens(after, languages[Path(relative).suffix]), before)

    def test_string_tokenizer_keeps_strings_whole(self) -> None:
        """The tokenizer used by the logic check drops comments only."""
        text = 'let a = "x // y" // note\nlet b = "z"\n'
        self.assertEqual(logic_tokens(text, "c"), ["let", "a", "=", '"x // y"', "let", "b", "=", '"z"'])

    def test_cli_runs_as_a_script(self) -> None:
        """The tool runs under python3 -I with its documented flags."""
        self.write("Sample.swift", "import Foundation\n")
        list_path = self.file_list(["Sample.swift"])

        result = subprocess.run(
            [
                sys.executable,
                "-I",
                str(TOOL),
                "--repo",
                str(self.root),
                "--files",
                str(list_path),
                "--dry-run",
            ],
            capture_output=True,
            text=True,
            check=False,
            timeout=120,
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines()[-1], "changed=1 headers=1 capitalized=0 moved=0 skipped=0")
        self.assertEqual(self.read("Sample.swift"), "import Foundation\n")

    def test_listed_path_outside_the_repo_stops_the_run(self) -> None:
        """A path that leaves the repo folder fails the run before any write."""
        outside = Path(tempfile.mkdtemp(prefix="apply-mechanical-outside-"))
        self.addCleanup(shutil.rmtree, outside, True)
        (outside / "Out.swift").write_text("let a = 1\n", encoding="utf-8")
        self.write("repo/Inside.swift", "let b = 2\n")
        repo = self.root / "repo"
        for entry in ("../" + outside.name + "/Out.swift", str(outside / "Out.swift")):
            listing = self.root / "files.txt"
            listing.write_text(f"Inside.swift\n{entry}\n", encoding="utf-8")
            errors = io.StringIO()
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(errors):
                code = apply_mechanical.main(["--repo", str(repo), "--files", str(listing)])
            self.assertEqual(code, 2, entry)
            self.assertIn("is outside", errors.getvalue())
            self.assertEqual(self.read("repo/Inside.swift"), "let b = 2\n")
            self.assertEqual((outside / "Out.swift").read_text(encoding="utf-8"), "let a = 1\n")

    def test_trailing_directive_keeps_its_line(self) -> None:
        """A directive acts on its own line, so it is never moved off it."""
        body = (
            "let first = compute() // swiftlint:disable:this force_cast\n"
            "let second = other() // periphery:ignore\n"
        )
        self.write("Sample.swift", body)

        _, lines = self.run_tool(["Sample.swift"])

        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertIn("kept-trailing Sample.swift:1", lines)
        self.assertIn("kept-trailing Sample.swift:2", lines)
        self.assertEqual(self.read("Sample.swift"), "".join(header("Sample")) + body)

    def test_division_after_a_postfix_mark_is_scanned(self) -> None:
        """`total! / 2` is a division, so the comments of the file are handled."""
        self.write("Sample.swift", "let ratio = total! / 2 // half\nlet rest = left?.count ?? 0 / 2 // none\n")

        _, lines = self.run_tool(["Sample.swift"])

        # The first comment follows the header rule line, which keeps its case.
        self.assert_summary(lines, 1, 1, 1, 2)
        self.assertFalse([line for line in lines if line.startswith("kept ")], lines)

    def test_slash_after_a_marked_keyword_still_stops_the_scan(self) -> None:
        """`try! /a/` may open a regex literal, so only the header is written."""
        self.write("Sample.swift", "let found = try! /abc/.firstMatch(in: text) // result\n")

        _, lines = self.run_tool(["Sample.swift"])

        self.assert_summary(lines, 1, 1, 0, 0)
        self.assertIn("kept Sample.swift: cannot scan a bare regex literal", lines)

    def test_checker_finds_nothing_after_the_mechanical_layer(self) -> None:
        """Both tools read the same rules, so the checker passes what this tool wrote."""
        self.write(
            "App.swift",
            "import Foundation\n\n// httpd settings live here.\n"
            "let count = 1 // one value\n"
            "let half = total! / 2 // half of it\n"
            "let loaded = load() // swiftlint:disable:this force_try\n",
        )
        self.write(
            "tool.py",
            "# A small tool\n# -*- coding: utf-8 -*-\nimport os\n\n# lower case note.\nvalue = 1\n",
        )
        self.write("Package.swift", "// swift-tools-version: 5.9\nimport PackageDescription\n")
        self.write("bridge.m", "#import <Foundation/Foundation.h>\nint count = 1; // the count\n")
        self.write("run.sh", "#!/bin/bash\necho hi\n")
        files = ["App.swift", "tool.py", "Package.swift", "bridge.m", "run.sh"]

        code, _ = self.run_tool(files)
        self.assertEqual(code, 0)

        report = io.StringIO()
        with contextlib.redirect_stdout(report):
            checked = convention_check.main(
                [str(self.root), "--scope", str(self.file_list(files)), "--verbose"]
            )
        self.assertEqual(checked, 0, report.getvalue())
        self.assertEqual(report.getvalue().splitlines()[-1], "violations=0")


if __name__ == "__main__":
    unittest.main()
