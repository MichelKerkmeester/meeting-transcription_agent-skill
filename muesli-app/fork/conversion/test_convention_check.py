#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Convention Check Tests
# ───────────────────────────────────────────────────────────────
"""Tests for convention_check.py built in temporary folders."""
from __future__ import annotations

import contextlib
import io
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import convention_check

RULE_SLASH = convention_check.RULE_SLASH
RULE_HASH = convention_check.RULE_HASH

EXCLUSION_ENTRIES = [
    "native/muesli-native/sources/muesli-core/qwen3-asr/",
    "native/muesli-native/sources/muesli-llm/",
    "native/muesli-native/sources/gemma-audio-evaluation/",
    "native/ai-elements-swift/sources/ai-elements-swift/ai-icon.swift",
    "native/muesli-native/sources/muesli-native-app/whisper-preview-segment-seeker.swift",
]


def write_file(root: Path, relative: str, content: str) -> Path:
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return path


def swift_with_header(body: str) -> str:
    return f"{RULE_SLASH}\n// MODULE: Demo\n{RULE_SLASH}\n\n{body}"


def python_with_header(body: str) -> str:
    return f"{RULE_HASH}\n# MODULE: Demo\n{RULE_HASH}\n\n{body}"


def run_tool(root: Path, *args: str) -> tuple[int, str]:
    buffer = io.StringIO()
    with contextlib.redirect_stdout(buffer):
        code = convention_check.main([str(root), *args])
    return code, buffer.getvalue()


def run_tool_with_stderr(root: Path, *args: str) -> tuple[int, str, str]:
    stdout = io.StringIO()
    stderr = io.StringIO()
    with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
        code = convention_check.main([str(root), *args])
    return code, stdout.getvalue(), stderr.getvalue()


def summary(output: str) -> dict[str, int]:
    counts: dict[str, int] = {}
    for line in output.splitlines():
        for match in re.finditer(r"([a-z-]+)=(\d+)", line):
            counts[match.group(1)] = int(match.group(2))
    return counts


class ConventionCheckTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temp = tempfile.TemporaryDirectory()
        self.addCleanup(self._temp.cleanup)
        self.root = Path(self._temp.name)

    def assert_lowercase_count(self, body: str, expected: int) -> None:
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], expected, output)
        self.assertEqual(code, 0 if expected == 0 else 1, output)

    def test_header_missing_is_counted(self) -> None:
        write_file(self.root, "A.swift", "import Foundation\n")
        code, output = run_tool(self.root)
        self.assertEqual(summary(output)["header-missing"], 1, output)
        self.assertEqual(code, 1, output)

    def test_header_forms_accepted(self) -> None:
        write_file(
            self.root,
            "A.swift",
            f"{RULE_SLASH}\n// MODULE: Demo\n{RULE_SLASH}\n\nimport Foundation\n",
        )
        write_file(
            self.root,
            "Package.swift",
            f"// swift-tools-version: 5.9\n{RULE_SLASH}\n// MODULE: Package\n"
            f"{RULE_SLASH}\n\nimport PackageDescription\n",
        )
        write_file(
            self.root,
            "script.py",
            f"#!/usr/bin/env python3\n# -*- coding: utf-8 -*-\n{RULE_HASH}\n"
            f"# MODULE: Demo\n{RULE_HASH}\n\n\"\"\"Docstring.\"\"\"\n",
        )
        write_file(
            self.root,
            "script.sh",
            f"#!/bin/bash\n{RULE_HASH}\n# COMPONENT: BUILD\n{RULE_HASH}\n\nset -euo pipefail\n",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 4, output)
        self.assertEqual(counts["header-missing"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_header_forms_accepted_for_c_family(self) -> None:
        write_file(
            self.root,
            "a.m",
            f"{RULE_SLASH}\n// MODULE: Demo\n{RULE_SLASH}\n\nint main(void) {{ return 0; }}\n",
        )
        write_file(
            self.root,
            "b.h",
            f"{RULE_SLASH}\n// MODULE: Demo\n{RULE_SLASH}\n\nint value;\n",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["header-missing"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_package_swift_without_tools_version_has_no_header(self) -> None:
        write_file(
            self.root,
            "Package.swift",
            f"{RULE_SLASH}\n// MODULE: Package\n{RULE_SLASH}\n\n"
            "import PackageDescription\n",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 1, output)
        self.assertEqual(counts["header-missing"], 1, output)
        self.assertEqual(counts["violations"], 1, output)
        self.assertEqual(code, 1, output)

    def test_python_encoding_line_without_shebang_is_accepted(self) -> None:
        write_file(
            self.root,
            "a.py",
            f"# -*- coding: utf-8 -*-\n{RULE_HASH}\n# MODULE: Demo\n"
            f"{RULE_HASH}\n\nvalue = 1\n",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 1, output)
        self.assertEqual(counts["header-missing"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_shell_line_one_comment_without_header_is_counted(self) -> None:
        write_file(self.root, "script.sh", "# just a note\necho hi\n")
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 1, output)
        self.assertEqual(counts["skipped"], 0, output)
        self.assertEqual(counts["header-missing"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertEqual(counts["violations"], 1, output)
        self.assertNotIn("line 1 is code", output)
        self.assertEqual(code, 1, output)

    def test_comment_lowercase_is_counted(self) -> None:
        self.assert_lowercase_count("// lower case remark\n", 1)

    def test_lowercase_exempt_code_name(self) -> None:
        self.assert_lowercase_count("func accept() {}\n// accept can update anchors\n", 0)
        self.assert_lowercase_count("autoreleasepool {\n}\n// autoreleasepool keeps memory flat\n", 0)
        self.assert_lowercase_count("// nil means all meetings\n", 0)
        self.assert_lowercase_count("// scores[j] is the longest match\n", 0)

    def test_lowercase_word_only_in_a_comment_is_counted(self) -> None:
        self.assert_lowercase_count("// see accept(x) below.\n// accept the rest\n", 2)
        self.assert_lowercase_count("if true {\n}\n// if the input is empty, stop\n", 1)

    def test_lowercase_exempt_digit(self) -> None:
        self.assert_lowercase_count("// 2nd pass handles this\n", 0)

    def test_lowercase_exempt_underscore(self) -> None:
        self.assert_lowercase_count("// foo_bar is configured\n", 0)

    def test_lowercase_exempt_dot(self) -> None:
        self.assert_lowercase_count("// x.y is configured\n", 0)

    def test_lowercase_exempt_paren(self) -> None:
        self.assert_lowercase_count("// foo() is called\n", 0)

    def test_lowercase_exempt_colon(self) -> None:
        self.assert_lowercase_count("// key: value\n", 0)

    def test_lowercase_exempt_equals(self) -> None:
        self.assert_lowercase_count("// a=b holds\n", 0)

    def test_lowercase_exempt_slash(self) -> None:
        self.assert_lowercase_count("// and/or holds\n", 0)

    def test_lowercase_exempt_inner_capital(self) -> None:
        self.assert_lowercase_count("// camelCase is used\n", 0)

    def test_lowercase_exempt_http(self) -> None:
        self.assert_lowercase_count("// http://example.com/path\n", 0)

    def test_lowercase_exempt_https(self) -> None:
        self.assert_lowercase_count("// https://example.com/path\n", 0)

    def test_lowercase_exempt_www(self) -> None:
        self.assert_lowercase_count("// www.example.com/path\n", 0)

    def test_lowercase_exempt_directives(self) -> None:
        directives = [
            "swiftlint:disable all",
            "swift-tools-version: 5.9",
            "sourcery: AutoMockable",
            "swiftformat:disable",
            "periphery:ignore",
            "nolint",
            "shellcheck disable=SC2086",
            "pylint: disable=unused-variable",
            "noqa: E501",
            "type: ignore",
            "fmt: off",
            "pragma: no cover",
            "eslint no-unused-vars",
        ]
        body = "\n\n".join(f"// {line}" for line in directives) + "\n"
        self.assert_lowercase_count(body, 0)

    def test_lowercase_bare_type_and_fmt_are_not_directives(self) -> None:
        self.assert_lowercase_count("// type is inferred\n", 1)
        self.assert_lowercase_count("// fmt is short\n", 1)

    def test_lowercase_http_prefix_is_not_a_url(self) -> None:
        self.assert_lowercase_count("// httpx client is slow\n", 1)

    def test_lowercase_exempt_continuation(self) -> None:
        body = "// This sentence starts here\n// and continues on the next line\n"
        self.assert_lowercase_count(body, 0)

    def test_lowercase_after_full_stop_is_counted(self) -> None:
        body = "// This sentence ends.\n// lower starts here\n"
        self.assert_lowercase_count(body, 1)

    def test_comment_trailing_is_counted(self) -> None:
        body = "let value = 1 // Explain the value\n// Upper case remark\n"
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-trailing"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertEqual(code, 1, output)

    def test_comment_issue_id_is_counted(self) -> None:
        body = (
            "// Fixes #1234\n\n"
            "// PR 42\n\n"
            "// Issue 7\n\n"
            "// Too short #1\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-issue-id"], 3, output)
        self.assertEqual(counts["violations"], 3, output)
        self.assertEqual(code, 1, output)

    def test_comment_history_is_advice(self) -> None:
        write_file(self.root, "A.swift", swift_with_header("// This used to work\n"))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-history"], 1, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertIn("comment-history=1 (advice)", output.splitlines())
        self.assertEqual(code, 0, output)

    def test_double_slash_in_string_is_not_a_comment(self) -> None:
        body = 'let text = "// not a comment"\n// lower case after the string\n'
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(code, 1, output)

    def test_double_slash_in_raw_string_is_not_a_comment(self) -> None:
        body = (
            'let text = #"a"//b"#\n'
            "// lower case after the raw string\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(code, 1, output)

    def test_double_slash_in_multiline_string_is_not_a_comment(self) -> None:
        body = (
            'let text = """\n'
            "// not a comment\n"
            '"""\n'
            "// lower case after the multiline string\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(code, 1, output)

    def test_double_slash_in_extended_regex_is_not_a_comment(self) -> None:
        body = (
            "let pattern = #/a//b/#\n"
            "// lower case after the regex\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(code, 1, output)

    def test_backslash_before_closing_quote_keeps_later_comment(self) -> None:
        body = (
            'let normal = "a\\\\" // lower case after the normal string\n'
            'let raw = #"a\\\\"# // lower case after the raw string\n'
            'let raw_quote = #"a\\"# // lower case after the raw quote\n'
            'let raw_hash = ##"a\\#"## // lower case after the raw hash\n'
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 4, output)
        self.assertEqual(counts["comment-trailing"], 4, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(code, 1, output)

    def test_line_comment_inside_interpolation_is_counted(self) -> None:
        body = 'let s = "\\(a // lower case remark\n)"\n'
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 1, output)
        self.assertIn("A.swift:5: comment-lowercase", output)
        self.assertIn("A.swift:5: comment-trailing", output)
        self.assertEqual(code, 1, output)

    def test_hash_in_python_string_is_not_a_comment(self) -> None:
        body = 'text = "# not a comment"\nmore = """# still not a comment"""\n'
        write_file(self.root, "a.py", python_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(code, 0, output)

    def test_python_comments_are_measured(self) -> None:
        body = (
            "# lower case remark\n"
            "value = 1  # trailing remark\n"
            "# Fixes #1234\n"
            "# this used to work\n"
        )
        write_file(self.root, "a.py", python_with_header(body))
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 1, output)
        self.assertEqual(counts["comment-history"], 1, output)
        self.assertIn("a.py:5: comment-lowercase", output)
        self.assertNotIn("a.py:6: comment-trailing", output)
        self.assertIn("a.py:7: comment-issue-id", output)
        self.assertEqual(code, 1, output)

    def test_python_tokenizer_records_comment_text(self) -> None:
        comments = convention_check.tokenize(
            "#!/usr/bin/env python3\n"
            "# lower case remark\n"
            "value = 1  # trailing remark\n",
            "python",
        )
        self.assertEqual(
            [
                (comment.line, comment.text, comment.plain, comment.trailing)
                for comment in comments
            ],
            [
                (1, "!/usr/bin/env python3", False, False),
                (2, " lower case remark", True, False),
                (3, " trailing remark", True, True),
            ],
        )

    def test_hash_in_shell_string_and_heredoc_is_not_a_comment(self) -> None:
        quoted = (
            'text="a # not a comment"\n'
            "# lower case remark\n"
        )
        heredoc = (
            "cat <<'EOF'\n"
            "# not a comment\n"
            "EOF\n"
            "# lower case remark\n"
        )
        self.assertEqual(
            [
                (comment.line, comment.text, comment.plain, comment.trailing)
                for comment in convention_check.tokenize(quoted, "shell")
            ],
            [(2, " lower case remark", True, False)],
        )
        self.assertEqual(
            [
                (comment.line, comment.text, comment.plain, comment.trailing)
                for comment in convention_check.tokenize(heredoc, "shell")
            ],
            [(4, " lower case remark", True, False)],
        )

    def test_shell_tokenizer_records_comment_text(self) -> None:
        comments = convention_check.tokenize(
            "echo hi # lower case remark\n# Fixes #1234\n", "shell"
        )
        self.assertEqual(
            [
                (comment.line, comment.text, comment.plain, comment.trailing)
                for comment in comments
            ],
            [
                (1, " lower case remark", True, True),
                (2, " Fixes #1234", True, False),
            ],
        )

    def test_shell_comments_are_not_measured(self) -> None:
        body = (
            "echo hi  # trailing remark\n"
            "# lower case remark\n"
            "# Fixes #1234\n"
            "# this used to work\n"
        )
        write_file(
            self.root,
            "script.sh",
            f"#!/bin/bash\n{RULE_HASH}\n# COMPONENT: Demo\n{RULE_HASH}\n\n{body}",
        )
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertEqual(counts["comment-trailing"], 0, output)
        self.assertEqual(counts["comment-issue-id"], 0, output)
        self.assertEqual(counts["comment-history"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_slash_in_c_char_literal_is_not_a_comment(self) -> None:
        body = (
            "int main(void) {\n"
            "    char slash = '/';\n"
            "    char quote = '\"'; const char *text = \"value\"; "
            "// lower case remark\n"
            "    return 0;\n"
            "}\n"
        )
        write_file(
            self.root,
            "a.c",
            f"{RULE_SLASH}\n// MODULE: Demo\n{RULE_SLASH}\n\n{body}",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 1, output)
        self.assertEqual(code, 1, output)

    def test_doc_and_mark_comments_are_not_plain(self) -> None:
        body = "/// lower case doc\n// MARK: lower case mark\n//! lower case bang\n"
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertEqual(code, 0, output)

    def test_issue_id_in_doc_comment_is_counted(self) -> None:
        write_file(
            self.root,
            "A.swift",
            swift_with_header("/// Fixes #1234\n"),
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-issue-id"], 1, output)
        self.assertEqual(code, 1, output)

    def test_block_comment_fragments_keep_line_numbers(self) -> None:
        body = (
            "/* opening line\n"
            " * Fixes #1234\n"
            " * this used to work\n"
            " */\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-issue-id"], 1, output)
        self.assertEqual(counts["comment-history"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertIn("A.swift:6: comment-issue-id", output)
        self.assertIn("A.swift:7: comment-history", output)
        self.assertEqual(code, 1, output)

    def test_nested_block_comment_hides_inner_comment_text(self) -> None:
        body = (
            "/* outer\n"
            "   /* inner */\n"
            "   // lower case inside the block\n"
            "*/\n"
            "// lower case after the block\n"
        )
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertIn("A.swift:9: comment-lowercase", output)
        self.assertEqual(code, 1, output)

    def test_comment_after_block_comment_is_trailing(self) -> None:
        body = "let value = 1 /* note */ // lower case remark\n"
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(counts["comment-trailing"], 1, output)
        self.assertEqual(code, 1, output)

    def test_scope_limits_the_scanned_files(self) -> None:
        write_file(
            self.root, "A.swift", swift_with_header("// lower case in A\n")
        )
        write_file(
            self.root, "B.swift", swift_with_header("// lower case in B\n")
        )
        scope = write_file(self.root, "scope.txt", "B.swift\n")
        code, output = run_tool(self.root, "--scope", str(scope), "--verbose")
        counts = summary(output)
        self.assertEqual(counts["files"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertIn("B.swift:5: comment-lowercase", output)
        self.assertNotIn("A.swift", output)
        self.assertEqual(code, 1, output)

    def test_scope_missing_entries_fail(self) -> None:
        write_file(self.root, "A.swift", swift_with_header("// clean remark\n"))
        scope = write_file(
            self.root,
            "scope.txt",
            "A.swift\nMissing.swift\nSub/AlsoMissing.swift\n",
        )
        code, output, error = run_tool_with_stderr(
            self.root, "--scope", str(scope)
        )
        self.assertEqual(code, 2, error)
        self.assertEqual(
            error.splitlines(),
            [
                "convention_check.py: scope entry not found: Missing.swift",
                "convention_check.py: scope entry not found: Sub/AlsoMissing.swift",
            ],
        )
        self.assertEqual(output, "")

    def test_scope_empty_list_fails(self) -> None:
        scope = write_file(self.root, "scope.txt", "\n   \n\t\n")
        code, output, error = run_tool_with_stderr(
            self.root, "--scope", str(scope)
        )
        self.assertEqual(code, 2, error)
        self.assertEqual(
            error.splitlines(), ["convention_check.py: scope list is empty"]
        )
        self.assertEqual(output, "")

    def test_scope_existing_files_keep_their_treatment(self) -> None:
        write_file(self.root, "A.swift", swift_with_header("// lower case in A\n"))
        write_file(
            self.root,
            "native/muesli-native/sources/muesli-llm/Bad.swift",
            swift_with_header("// lower case in the excluded tree\n"),
        )
        write_file(self.root, "notes.txt", "plain text\n")
        scope = write_file(
            self.root,
            "scope.txt",
            "A.swift\nnative/muesli-native/sources/muesli-llm/Bad.swift\nnotes.txt\n",
        )
        code, output, error = run_tool_with_stderr(
            self.root, "--scope", str(scope)
        )
        counts = summary(output)
        self.assertEqual(error, "")
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(code, 1, output)

    def test_empty_root_without_scope_still_passes(self) -> None:
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_exclusions_file_has_five_entries(self) -> None:
        path = Path(convention_check.__file__).resolve().with_name("exclusions.txt")
        entries = convention_check.load_exclusions(path)
        self.assertEqual(entries, EXCLUSION_ENTRIES)
        lines = path.read_text(encoding="utf-8").splitlines()
        comments = [line for line in lines if line.strip().startswith("#")]
        self.assertEqual(len(comments), 2)

    def test_exclusions_match_suffixes(self) -> None:
        entries = EXCLUSION_ENTRIES
        self.assertTrue(
            convention_check.is_excluded(
                "native/muesli-native/sources/muesli-core/qwen3-asr/Sub/File.swift",
                entries,
            )
        )
        self.assertTrue(
            convention_check.is_excluded(
                "muesli-app/native/muesli-native/sources/muesli-llm/File.swift",
                entries,
            )
        )
        self.assertTrue(
            convention_check.is_excluded(
                "native/ai-elements-swift/sources/ai-elements-swift/ai-icon.swift",
                entries,
            )
        )
        self.assertFalse(
            convention_check.is_excluded(
                "native/muesli-native/sources/muesli-core/Other.swift",
                entries,
            )
        )
        self.assertTrue(
            convention_check.is_excluded(
                "muesli-native/sources/muesli-llm/File.swift",
                entries,
                root_name="native",
            )
        )
        self.assertTrue(
            convention_check.is_excluded(
                "muesli-app/scripts/codegen/Generated.swift",
                ["scripts/codegen/"],
            )
        )
        self.assertTrue(
            convention_check.is_excluded(
                "codegen/Generated.swift",
                ["scripts/codegen/"],
                root_name="scripts",
            )
        )

    def test_exclusions_skip_files_during_a_run(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            write_file(
                root,
                "native/muesli-native/sources/muesli-llm/Bad.swift",
                swift_with_header("// lower case remark\n"),
            )
            write_file(
                root,
                "native/muesli-native/sources/muesli-core/Good.swift",
                swift_with_header("// lower case remark\n"),
            )
            code, output = run_tool(root)
        counts = summary(output)
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 1, output)
        self.assertEqual(code, 1, output)

    def test_exclusions_match_from_above_the_app_tree(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            write_file(
                root,
                "muesli-app/native/muesli-native/sources/muesli-llm/Bad.swift",
                swift_with_header("// lower case remark\n"),
            )
            write_file(
                root,
                "muesli-app/native/muesli-native/sources/muesli-core/Good.swift",
                swift_with_header("// Upper case remark\n"),
            )
            code, output = run_tool(root)
        counts = summary(output)
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_exclusions_match_when_root_is_the_native_folder(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "native"
            write_file(
                root,
                "muesli-native/sources/muesli-llm/Bad.swift",
                swift_with_header("// lower case remark\n"),
            )
            write_file(
                root,
                "muesli-native/sources/muesli-core/Good.swift",
                swift_with_header("// Upper case remark\n"),
            )
            code, output = run_tool(root)
        counts = summary(output)
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_exclusion_file_entry_is_skipped_in_a_run(self) -> None:
        write_file(
            self.root,
            "native/muesli-native/sources/muesli-llm/Generated.swift",
            swift_with_header("// lower case remark\n"),
        )
        write_file(
            self.root,
            "A.swift",
            swift_with_header("// Upper case remark\n"),
        )
        entry = "native/muesli-native/sources/muesli-llm/Generated.swift"
        with mock.patch.object(
            convention_check, "load_exclusions", return_value=[entry]
        ):
            code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["files"], 2, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["comment-lowercase"], 0, output)
        self.assertIn(
            "skipped native/muesli-native/sources/muesli-llm/Generated.swift: excluded",
            output,
        )
        self.assertEqual(code, 0, output)

    def test_clean_file_has_zero_violations(self) -> None:
        body = "// This comment is clean.\nlet value = 1\n"
        write_file(self.root, "A.swift", swift_with_header(body))
        code, output = run_tool(self.root)
        self.assertEqual(
            output.splitlines(),
            [
                "header-missing=0",
                "comment-lowercase=0",
                "comment-trailing=0",
                "comment-issue-id=0",
                "comment-history=0 (advice)",
                "files=1 skipped=0",
                "violations=0",
            ],
        )
        self.assertEqual(code, 0)

    def test_shell_line_one_code_is_skipped(self) -> None:
        write_file(self.root, "script.sh", "echo hi\n")
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertIn("skipped script.sh: line 1 is code", output)
        self.assertEqual(counts["files"], 1, output)
        self.assertEqual(counts["skipped"], 1, output)
        self.assertEqual(counts["header-missing"], 0, output)
        self.assertEqual(counts["violations"], 0, output)
        self.assertEqual(code, 0, output)

    def test_python_encoding_on_line_two_below_a_comment_is_accepted(self) -> None:
        write_file(
            self.root,
            "a.py",
            f"# A small tool\n# -*- coding: utf-8 -*-\n{RULE_HASH}\n# MODULE: Demo\n"
            f"{RULE_HASH}\n\nvalue = 1\n",
        )
        code, output = run_tool(self.root)
        counts = summary(output)
        self.assertEqual(counts["header-missing"], 0, output)
        self.assertEqual(code, 0, output)

    def test_trailing_directive_is_not_counted(self) -> None:
        write_file(
            self.root,
            "a.swift",
            swift_with_header(
                "let first = compute() // swiftlint:disable:this force_cast\n"
                "let second = 2 // Plain remark\n"
            ),
        )
        code, output = run_tool(self.root, "--verbose")
        counts = summary(output)
        self.assertEqual(counts["comment-trailing"], 1, output)
        self.assertIn("a.swift:6: comment-trailing", output)
        self.assertEqual(code, 1, output)


if __name__ == "__main__":
    unittest.main()
