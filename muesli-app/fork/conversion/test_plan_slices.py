#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: PLAN SLICES TESTS
# ───────────────────────────────────────────────────────────────
"""
Tests for plan_slices.py.

Usage: python3 -I -m unittest discover -s . -p "test_*.py"

Every test builds its inputs in a temporary folder that is a git repository.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent / "plan_slices.py"
EXCLUSIONS = Path(__file__).resolve().parent / "exclusions.txt"


class PlanSlicesTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self._temporary.cleanup)
        self.root = Path(self._temporary.name)

    def write(self, relative: str, content: str) -> Path:
        return self.write_bytes(relative, content.encode("utf-8"))

    def write_bytes(self, relative: str, content: bytes) -> Path:
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        return path

    def write_lines(self, relative: str, count: int) -> None:
        self.write(relative, "".join(f"line {number}\n" for number in range(1, count + 1)))

    def write_list(self, relative: str, paths: list[str]) -> None:
        self.write(relative, "".join(f"{path}\n" for path in paths))

    def git(self, *arguments: str) -> None:
        subprocess.run(
            ["git", "-C", str(self.root), *arguments],
            check=True,
            capture_output=True,
            text=True,
        )

    def track(self) -> None:
        self.git("init", "-q")
        self.git("add", "-A")

    def run_tool(self, *arguments: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, "-I", str(TOOL), *arguments],
            capture_output=True,
            text=True,
            check=False,
            cwd=str(self.root),
        )

    def first_exclusion(self, folder: bool) -> str:
        for line in EXCLUSIONS.read_text(encoding="utf-8").splitlines():
            entry = line.strip()
            if not entry or entry.startswith("#"):
                continue
            if entry.endswith("/") == folder:
                return entry
        self.fail(f"exclusions.txt holds no {'folder' if folder else 'file'} entry")
        raise AssertionError


class ListCommandTest(PlanSlicesTest):
    def test_prints_scope_paths_sorted(self) -> None:
        for relative in ("b.py", "a.py", "sub/c.py", "sub/deep/d.py", "notes.txt"):
            self.write_lines(relative, 1)
        self.track()

        result = self.run_tool("list", str(self.root), "**/*.py")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["a.py", "b.py", "sub/c.py", "sub/deep/d.py"],
        )

    def test_star_stays_inside_one_folder(self) -> None:
        self.write_lines("top.py", 1)
        self.write_lines("sub/deep.py", 1)
        self.track()

        result = self.run_tool("list", str(self.root), "*.py")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["top.py"])

    def test_matches_a_character_range(self) -> None:
        self.write_lines("sub/c.py", 1)
        self.write_lines("sub/z.py", 1)
        self.track()

        result = self.run_tool("list", str(self.root), "sub/[a-l].py")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["sub/c.py"])

    def test_matches_one_character(self) -> None:
        self.write_lines("sub/c.py", 1)
        self.write_lines("sub/cd.py", 1)
        self.write_lines("sub/deep/d.py", 1)
        self.track()

        result = self.run_tool("list", str(self.root), "sub/?.py")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["sub/c.py"])

    def test_drops_a_file_in_an_excluded_folder(self) -> None:
        folder = self.first_exclusion(folder=True)
        self.write_lines(f"{folder}dropped.py", 1)
        self.write_lines("native/muesli-native/sources/muesli-core/kept.py", 1)
        self.track()

        result = self.run_tool("list", str(self.root), "native/**/*.py")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["native/muesli-native/sources/muesli-core/kept.py"],
        )

    def test_drops_an_excluded_file(self) -> None:
        entry = self.first_exclusion(folder=False)
        self.write_lines(entry, 1)
        self.write_lines(f"{entry}.keep", 1)
        self.track()

        result = self.run_tool("list", str(self.root), "native/**")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), [f"{entry}.keep"])

    def test_drops_an_excluded_folder_below_a_root_inside_the_app_tree(self) -> None:
        folder = self.first_exclusion(folder=True)
        self.write_lines(f"muesli-app/{folder}dropped.swift", 1)
        self.write_lines(
            "muesli-app/native/muesli-native/sources/muesli-core/kept.swift", 1
        )
        self.track()

        result = self.run_tool(
            "list",
            str(self.root / "muesli-app" / "native"),
            "muesli-native/**/*.swift",
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["muesli-native/sources/muesli-core/kept.swift"],
        )

    def test_reports_a_folder_it_cannot_list(self) -> None:
        absent = self.root / "absent"

        result = self.run_tool("list", str(absent), "*.py")

        self.assertEqual(result.returncode, 2)
        self.assertIn("error:", result.stderr)


class SlicesCommandTest(PlanSlicesTest):
    def test_packs_in_list_order_and_rotates_executors(self) -> None:
        self.write_lines("a.py", 2)
        self.write_lines("b.py", 2)
        self.write_lines("c.py", 3)
        self.write_lines("d.py", 2)
        self.track()
        self.write_list("files.txt", ["a.py", "b.py", "c.py", "d.py"])

        result = self.run_tool(
            "slices",
            "files.txt",
            "--max-lines",
            "4",
            "--executors",
            "vibe,go",
            "--root",
            str(self.root),
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            [
                "s001\tvibe\t4\ta.py b.py",
                "s002\tgo\t3\tc.py",
                "s003\tvibe\t2\td.py",
            ],
        )

    def test_puts_a_file_above_the_budget_alone(self) -> None:
        self.write_lines("big.py", 9)
        self.write_lines("one.py", 1)
        self.write_lines("two.py", 1)
        self.track()
        self.write_list("files.txt", ["big.py", "one.py", "two.py"])

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "2", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["s001\tvibe\t9\tbig.py", "s002\tvibe\t2\tone.py two.py"],
        )

    def test_counts_paths_relative_to_root(self) -> None:
        self.write_lines("outer/inner/two.py", 2)
        self.track()
        self.write_list("files.txt", ["inner/two.py"])

        result = self.run_tool(
            "slices",
            "files.txt",
            "--max-lines",
            "5",
            "--executors",
            "vibe",
            "--root",
            str(self.root / "outer"),
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["s001\tvibe\t2\tinner/two.py"])

    def test_reports_a_path_it_cannot_read(self) -> None:
        self.write_list("files.txt", ["gone.py"])
        self.track()

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "5", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 2)
        self.assertIn("cannot read", result.stderr)
        self.assertIn("gone.py", result.stderr)

    def test_reads_a_duplicate_line_once(self) -> None:
        self.write_lines("a.py", 2)
        self.write_lines("b.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py", "a.py", "b.py"])

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "9", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["s001\tvibe\t3\ta.py b.py"])

    def test_flushes_a_partial_slice_before_a_file_above_the_budget(self) -> None:
        self.write_lines("one.py", 1)
        self.write_lines("two.py", 1)
        self.write_lines("big.py", 9)
        self.track()
        self.write_list("files.txt", ["one.py", "two.py", "big.py"])

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "2", "--executors", "vibe,go"
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["s001\tvibe\t2\tone.py two.py", "s002\tgo\t9\tbig.py"],
        )

    def test_keeps_a_file_that_reaches_the_budget_in_one_slice(self) -> None:
        self.write_lines("one.py", 1)
        self.write_lines("three.py", 3)
        self.write_lines("four.py", 4)
        self.track()
        self.write_list("files.txt", ["one.py", "three.py", "four.py"])

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "4", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            result.stdout.splitlines(),
            ["s001\tvibe\t4\tone.py three.py", "s002\tvibe\t4\tfour.py"],
        )

    def test_rejects_a_negative_line_budget(self) -> None:
        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "-1", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 2)
        self.assertIn("must not be negative", result.stderr)

    def test_rejects_an_empty_executor_list(self) -> None:
        for argument in ("", " , "):
            with self.subTest(executors=argument):
                result = self.run_tool(
                    "slices",
                    "files.txt",
                    "--max-lines",
                    "5",
                    "--executors",
                    argument,
                )

                self.assertEqual(result.returncode, 2)
                self.assertIn("at least one name", result.stderr)

    def test_reports_a_path_that_holds_a_space(self) -> None:
        self.write_list("files.txt", ["a b.py"])

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "5", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 2)
        self.assertNotIn("Traceback", result.stderr)
        self.assertIn("space", result.stderr)
        self.assertIn("a b.py", result.stderr)

    def test_reports_a_file_list_that_is_not_utf8(self) -> None:
        self.write_bytes("files.txt", b"a.py\n\xff\n")

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "5", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 2)
        self.assertNotIn("Traceback", result.stderr)
        self.assertIn("cannot decode", result.stderr)
        self.assertIn("files.txt", result.stderr)


class VerifyCommandTest(PlanSlicesTest):
    def test_accepts_a_complete_plan(self) -> None:
        self.write_lines("a.py", 1)
        self.write_lines("b.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py", "b.py"])
        self.write("slices.txt", "s001\tvibe\t2\ta.py b.py\n")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "slices-ok")

    def test_reports_a_file_in_two_slices(self) -> None:
        self.write_lines("a.py", 1)
        self.write_lines("b.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py", "b.py"])
        self.write(
            "slices.txt",
            "s001\tvibe\t1\ta.py\ns002\tgo\t2\ta.py b.py\n",
        )

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout.splitlines(), ["duplicate a.py"])

    def test_reports_a_missing_file(self) -> None:
        self.write_lines("a.py", 1)
        self.write_lines("b.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py", "b.py"])
        self.write("slices.txt", "s001\tvibe\t1\ta.py\n")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout.splitlines(), ["missing b.py"])

    def test_reports_a_file_outside_the_list(self) -> None:
        self.write_lines("a.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py"])
        self.write("slices.txt", "s001\tvibe\t2\ta.py ghost.py\n")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout.splitlines(), ["unknown ghost.py"])

    def test_reports_a_slices_file_it_cannot_read(self) -> None:
        self.write_list("files.txt", ["a.py"])
        self.track()

        result = self.run_tool("verify", "absent.txt", "files.txt")

        self.assertEqual(result.returncode, 2)
        self.assertIn("cannot read", result.stderr)

    def test_reports_a_file_list_it_cannot_read(self) -> None:
        self.write("slices.txt", "s001\tvibe\t1\ta.py\n")

        result = self.run_tool("verify", "slices.txt", "absent.txt")

        self.assertEqual(result.returncode, 2)
        self.assertIn("cannot read", result.stderr)
        self.assertIn("absent.txt", result.stderr)

    def test_reports_a_slices_file_that_is_not_utf8(self) -> None:
        self.write_list("files.txt", ["a.py"])
        self.write_bytes("slices.txt", b"s001\tvibe\t1\ta.py\n\xff\n")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 2)
        self.assertNotIn("Traceback", result.stderr)
        self.assertIn("cannot decode", result.stderr)
        self.assertIn("slices.txt", result.stderr)

    def test_reports_a_row_with_too_few_fields(self) -> None:
        self.write_lines("a.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py"])
        self.write("slices.txt", "s001\tvibe\t1\ta.py\ns002\tvibe\t2\n")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout.splitlines(), ["bad-row 2"])

    def test_reports_a_path_that_holds_a_tab(self) -> None:
        self.write("slices.txt", "s001\tvibe\t1\ta.py\n")
        self.write_list("files.txt", ["a\tb.py"])

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 2)
        self.assertNotIn("Traceback", result.stderr)
        self.assertIn("tab", result.stderr)


class RoundTripTest(PlanSlicesTest):
    def test_verifies_a_plan_it_wrote(self) -> None:
        self.write_lines("a.py", 2)
        self.write_lines("b.py", 3)
        self.write_lines("c.py", 1)
        self.track()
        self.write_list("files.txt", ["a.py", "b.py", "a.py", "c.py"])

        slices = self.run_tool(
            "slices", "files.txt", "--max-lines", "3", "--executors", "vibe,go"
        )

        self.assertEqual(slices.returncode, 0, slices.stderr)
        self.assertEqual(
            slices.stdout.splitlines(),
            ["s001\tvibe\t2\ta.py", "s002\tgo\t3\tb.py", "s003\tvibe\t1\tc.py"],
        )
        self.write("slices.txt", slices.stdout)

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout.strip(), "slices-ok")


class EmptyListTest(PlanSlicesTest):
    def test_verify_rejects_an_empty_file_list(self) -> None:
        self.write("files.txt", "\n")
        self.write("slices.txt", "")

        result = self.run_tool("verify", "slices.txt", "files.txt")

        self.assertEqual(result.returncode, 2, result.stdout)
        self.assertNotIn("slices-ok", result.stdout)
        self.assertIn("file list is empty", result.stderr)

    def test_slices_rejects_an_empty_file_list(self) -> None:
        self.write("files.txt", "")

        result = self.run_tool(
            "slices", "files.txt", "--max-lines", "10", "--executors", "vibe"
        )

        self.assertEqual(result.returncode, 2, result.stdout)
        self.assertIn("file list is empty", result.stderr)


class HeaderTest(unittest.TestCase):
    def test_module_carries_the_component_header(self) -> None:
        lines = TOOL.read_text(encoding="utf-8").splitlines()
        rule = "# " + "\u2500" * 63

        self.assertEqual(lines[0], "#!/usr/bin/env python3")
        self.assertEqual(lines[1], rule)
        self.assertEqual(lines[2], "# COMPONENT: PLAN SLICES")
        self.assertEqual(lines[3], rule)


if __name__ == "__main__":
    raise SystemExit(unittest.main())
