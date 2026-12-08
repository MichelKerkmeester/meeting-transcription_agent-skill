#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Check Catalog Anchors Tests
# ───────────────────────────────────────────────────────────────
"""Tests for check_catalog_anchors.py built in temporary folders."""
from __future__ import annotations

import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Sequence

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_catalog_anchors

APP_SOURCE = "// The app module.\nfunc startApp() {\n    run()\n}\n"
LONG_WORD_SOURCE = "// The app module.\nfunc startApplication() {\n    run()\n}\n"
TABLE_HEADER = "| File | Layer | Role |"
TABLE_RULE = "| --- | --- | --- |"
UPSTREAM_ORIGINS = ("- Origin: upstream",)
ANCHOR_ROW = "| `src/app.swift` | Handler | line 2: startApp begins the app |"


def write_file(path: Path, content: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return path


def entry_text(
    rows: Sequence[str],
    origin_lines: Sequence[str] = UPSTREAM_ORIGINS,
    with_table: bool = True,
) -> str:
    lines = ["---", "title: Example Entry", "---", "", "### Implementation", ""]
    if with_table:
        lines.extend([TABLE_HEADER, TABLE_RULE, *rows, ""])
    lines.extend(origin_lines)
    return "\n".join(lines) + "\n"


def root_text(labels: Sequence[str]) -> str:
    lines = ["# Feature Catalog", ""]
    for label in labels:
        title = label[: -len(".md")]
        lines.extend([f"### {title}", "", f"See [the entry]({label}).", ""])
    return "\n".join(lines)


def run_tool(*args: str) -> tuple[int, list[str]]:
    code, lines, _error = run_tool_with_stderr(*args)
    return code, lines


def run_tool_with_stderr(*args: str) -> tuple[int, list[str], str]:
    stdout = io.StringIO()
    stderr = io.StringIO()
    with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
        code = check_catalog_anchors.main([str(arg) for arg in args])
    return code, stdout.getvalue().splitlines(), stderr.getvalue()


class CheckCatalogAnchorsTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temp = tempfile.TemporaryDirectory()
        self.addCleanup(self._temp.cleanup)
        self.base = Path(self._temp.name)
        self.catalog = self.base / "catalog"
        self.app = self.base / "app"
        self.catalog.mkdir()
        self.app.mkdir()

    def write_app(self, source: str = APP_SOURCE) -> None:
        write_file(self.app / "src" / "app.swift", source)

    def write_entry(
        self,
        category: str,
        name: str,
        rows: Sequence[str],
        origin_lines: Sequence[str] = UPSTREAM_ORIGINS,
        with_table: bool = True,
    ) -> None:
        path = self.catalog / category / f"{name}.md"
        write_file(path, entry_text(rows, origin_lines, with_table))

    def write_root(self, labels: Sequence[str]) -> None:
        write_file(self.catalog / "feature-catalog.md", root_text(labels))

    def catalog_args(self) -> list[str]:
        return ["--catalog", str(self.catalog), "--root", str(self.app)]

    def test_good_catalog_prints_only_the_summary(self) -> None:
        self.write_app()
        self.write_entry("group", "entry", [ANCHOR_ROW])
        self.write_root(["group/entry.md"])
        code, lines, error = run_tool_with_stderr(*self.catalog_args())
        self.assertEqual(lines, ["entries=1 anchors=1 violations=0"])
        self.assertEqual(error, "")
        self.assertEqual(code, 0)

    def test_file_cell_that_names_no_file_is_reported(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "entry",
            ["| `src/absent.swift` | Handler | line 1: startApp begins the app |"],
        )
        self.write_root(["group/entry.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: not a file: src/absent.swift",
                "entries=1 anchors=1 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_line_past_the_end_and_line_zero_are_out_of_range(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "entry",
            [
                "| `src/app.swift` | Handler | line 9: startApp begins the app |",
                "| `src/app.swift` | Handler | line 0: startApp begins the app |",
            ],
        )
        self.write_root(["group/entry.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: line out of range: src/app.swift:9",
                "group/entry.md: line out of range: src/app.swift:0",
                "entries=1 anchors=2 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_symbol_that_stands_on_another_line_is_reported(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "entry",
            ["| `src/app.swift` | Handler | line 2: run starts the work |"],
        )
        self.write_root(["group/entry.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: symbol not on line: src/app.swift:2 run",
                "entries=1 anchors=1 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_symbol_inside_a_longer_word_is_not_on_the_line(self) -> None:
        self.write_app(LONG_WORD_SOURCE)
        self.write_entry("group", "entry", [ANCHOR_ROW])
        self.write_root(["group/entry.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: symbol not on line: src/app.swift:2 startApp",
                "entries=1 anchors=1 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_entries_without_an_anchored_row_are_reported(self) -> None:
        self.write_app()
        self.write_entry("group", "alpha", ["| `src/app.swift` | Handler | Handler layer |"])
        # The beta entry carries the heading but no implementation table.
        self.write_entry("group", "beta", [], with_table=False)
        self.write_root(["group/alpha.md", "group/beta.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/alpha.md: no anchored row",
                "group/beta.md: no anchored row",
                "entries=2 anchors=0 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_origin_line_missing_malformed_and_repeated(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "double",
            [ANCHOR_ROW],
            ("- Origin: upstream", "* Origin: fork-added (alpha-feature)"),
        )
        self.write_entry("group", "malformed", [ANCHOR_ROW], ("- Origin: fork-added",))
        self.write_entry("group", "missing", [ANCHOR_ROW], ())
        self.write_root(["group/double.md", "group/malformed.md", "group/missing.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/double.md: malformed origin line",
                "group/malformed.md: malformed origin line",
                "group/missing.md: no origin line",
                "entries=3 anchors=3 violations=3",
            ],
        )
        self.assertEqual(code, 1)

    def test_three_origin_forms_are_accepted(self) -> None:
        self.write_app()
        self.write_entry("group", "one", [ANCHOR_ROW], ("- Origin: upstream",))
        self.write_entry("group", "two", [ANCHOR_ROW], ("* Origin: fork-added (beta-thing)",))
        self.write_entry("group", "three", [ANCHOR_ROW], ("- Origin: fork-changed (ui2)",))
        self.write_root(["group/one.md", "group/two.md", "group/three.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(lines, ["entries=3 anchors=3 violations=0"])
        self.assertEqual(code, 0)

    def test_bad_path_segments_name_the_folder_and_the_file(self) -> None:
        self.write_app()
        self.write_entry("Group", "entry_one", [ANCHOR_ROW])
        self.write_root(["Group/entry_one.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "Group/entry_one.md: bad path segment: Group",
                "Group/entry_one.md: bad path segment: entry_one",
                "entries=1 anchors=1 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_entry_without_a_root_link_and_a_missing_root_file(self) -> None:
        self.write_app()
        self.write_entry("group", "linked", [ANCHOR_ROW])
        self.write_entry("group", "unlinked", [ANCHOR_ROW])
        self.write_root(["group/linked.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/unlinked.md: no H3 in root file",
                "entries=2 anchors=2 violations=1",
            ],
        )
        self.assertEqual(code, 1)

        (self.catalog / "feature-catalog.md").unlink()
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/linked.md: no H3 in root file",
                "group/unlinked.md: no H3 in root file",
                "entries=2 anchors=2 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_root_section_holds_its_h4_lines_and_ends_at_the_next_h2(self) -> None:
        self.write_app()
        self.write_entry("group", "under-h4", [ANCHOR_ROW])
        self.write_entry("group", "after-h3", [ANCHOR_ROW])
        self.write_entry("group", "after-h2", [ANCHOR_ROW])
        write_file(
            self.catalog / "feature-catalog.md",
            "\n".join(
                [
                    "# Feature Catalog",
                    "",
                    "### Under H4",
                    "",
                    "#### Source Files",
                    "",
                    "See [the entry](group/under-h4.md).",
                    "",
                    "## Next Part",
                    "",
                    "See [the entry](group/after-h2.md).",
                    "",
                    "### Empty",
                    "",
                    "## Last Part",
                    "",
                    "See [the entry](group/after-h3.md).",
                    "",
                ]
            ),
        )
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/after-h2.md: no H3 in root file",
                "group/after-h3.md: no H3 in root file",
                "entries=3 anchors=3 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_inventory_reports_a_missing_entry_and_a_missing_row(self) -> None:
        self.write_app()
        self.write_entry("group", "entry", [ANCHOR_ROW])
        self.write_entry("group", "lonely", [ANCHOR_ROW])
        self.write_root(["group/entry.md", "group/lonely.md"])
        inventory = write_file(
            self.base / "inventory.tsv",
            "category\tname\ttitle\n"
            "group\tentry\tThe entry\n"
            "group\tghost\tThe ghost\n",
        )
        code, lines = run_tool(*self.catalog_args(), "--inventory", str(inventory))
        self.assertEqual(
            lines,
            [
                "group/lonely.md: no inventory row",
                "group/ghost.md: no entry",
                "entries=2 anchors=2 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_features_check_unknown_names_and_unnamed_rows(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "known",
            [ANCHOR_ROW],
            ("- Origin: fork-added (alpha-feature)",),
        )
        self.write_entry(
            "group",
            "unknown",
            [ANCHOR_ROW],
            ("- Origin: fork-changed (unknown-thing)",),
        )
        self.write_root(["group/known.md", "group/unknown.md"])
        features = write_file(
            self.base / "features.tsv",
            "name\tnumber\tkind\n"
            "alpha-feature\t1\tfeature\n"
            "ghost-feature\t2\tfeature\n"
            "test-batch\t3\ttests\n",
        )
        code, lines = run_tool(*self.catalog_args(), "--features", str(features))
        self.assertEqual(
            lines,
            [
                "group/unknown.md: unknown fork feature: unknown-thing",
                "features.tsv: fork feature not named: ghost-feature",
                "entries=2 anchors=2 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_origin_that_names_a_row_of_another_kind_is_unknown(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "feature-row",
            [ANCHOR_ROW],
            ("- Origin: fork-added (alpha-feature)",),
        )
        self.write_entry(
            "group",
            "tests-row",
            [ANCHOR_ROW],
            ("- Origin: fork-changed (test-batch)",),
        )
        self.write_root(["group/feature-row.md", "group/tests-row.md"])
        features = write_file(
            self.base / "features.tsv",
            "name\tnumber\tkind\n"
            "alpha-feature\t1\tfeature\n"
            "test-batch\t2\ttests\n",
        )
        code, lines = run_tool(*self.catalog_args(), "--features", str(features))
        self.assertEqual(
            lines,
            [
                "group/tests-row.md: unknown fork feature: test-batch",
                "entries=2 anchors=2 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_test_table_file_that_does_not_exist_is_reported(self) -> None:
        self.write_app()
        write_file(self.app / "tests" / "app-tests.swift", "// A test file.\n")
        tests_table = "\n".join(
            [
                "",
                "### Validation And Tests",
                "",
                "| File | Type | Role |",
                "|---|---|---|",
                "| `tests/app-tests.swift` | Automated test | Exercises the entry |",
                "| `tests/missing-tests.swift` | Automated test | Names no file |",
                "",
            ]
        )
        path = self.catalog / "group" / "entry.md"
        write_file(path, entry_text([ANCHOR_ROW], [tests_table, *UPSTREAM_ORIGINS]))
        self.write_entry("group", "plain", [ANCHOR_ROW])
        self.write_root(["group/entry.md", "group/plain.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: not a file: tests/missing-tests.swift",
                "entries=2 anchors=2 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_root_link_that_names_no_entry_is_reported(self) -> None:
        self.write_app()
        self.write_entry("group", "entry", [ANCHOR_ROW])
        write_file(
            self.catalog / "feature-catalog.md",
            "\n".join(
                [
                    "# Feature Catalog",
                    "",
                    "See [the list](../fork/features.tsv) and [a guide](../docs/guide.md).",
                    "",
                    "### Entry",
                    "",
                    "See [the entry](group/entry.md).",
                    "",
                    "### Gone",
                    "",
                    "See [the entry](group/gone.md).",
                    "",
                    "## Fork Features",
                    "",
                    "| Fork feature | Entry |",
                    "|---|---|",
                    "| `alpha` | [Moved](other/moved.md) |",
                    "| `beta` | [Gone](group/gone.md) |",
                    "",
                ]
            ),
        )
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "feature-catalog.md: link to no entry: group/gone.md",
                "feature-catalog.md: link to no entry: other/moved.md",
                "entries=1 anchors=1 violations=2",
            ],
        )
        self.assertEqual(code, 1)

    def test_bad_arguments_exit_two_without_a_summary(self) -> None:
        self.write_app()
        self.write_entry("group", "entry", [ANCHOR_ROW])
        self.write_root(["group/entry.md"])
        plain_file = write_file(self.base / "plain.txt", "Not a folder.\n")
        bad_inventory = write_file(
            self.base / "inventory.tsv",
            "name\ttitle\nentry\tThe entry\n",
        )
        # Each case fails the argument check before the catalog is read.
        cases = [
            ["--catalog", str(self.catalog)],
            ["--catalog", str(plain_file), "--root", str(self.app)],
            [
                "--catalog",
                str(self.catalog),
                "--root",
                str(self.app),
                "--inventory",
                str(bad_inventory),
            ],
        ]
        for args in cases:
            with self.subTest(args=args):
                code, lines, error = run_tool_with_stderr(*args)
                self.assertEqual(code, 2, error)
                self.assertNotIn("entries=", "\n".join(lines))
                self.assertTrue(error.strip(), "expected a message on standard error")

    def test_non_anchored_row_with_a_missing_file_is_reported(self) -> None:
        self.write_app()
        self.write_entry(
            "group",
            "entry",
            [
                ANCHOR_ROW,
                "| `src/absent.swift` | Handler | Handler layer |",
            ],
        )
        self.write_root(["group/entry.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "group/entry.md: not a file: src/absent.swift",
                "entries=1 anchors=1 violations=1",
            ],
        )
        self.assertEqual(code, 1)

    def test_findings_are_sorted_by_label_and_every_anchor_is_counted(self) -> None:
        self.write_app()
        # The beta entry is written first to prove the findings are sorted.
        self.write_entry(
            "beta",
            "two",
            [
                "| `src/app.swift` | Handler | line 3: run starts the work |",
                "| `src/app.swift` | Handler | line 99: startApp begins the app |",
            ],
        )
        self.write_entry(
            "alpha",
            "one",
            [
                ANCHOR_ROW,
                "| `src/app.swift` | Handler | line 2: run starts the work |",
            ],
        )
        self.write_root(["alpha/one.md", "beta/two.md"])
        code, lines = run_tool(*self.catalog_args())
        self.assertEqual(
            lines,
            [
                "alpha/one.md: symbol not on line: src/app.swift:2 run",
                "beta/two.md: line out of range: src/app.swift:99",
                "entries=2 anchors=4 violations=2",
            ],
        )
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main()
