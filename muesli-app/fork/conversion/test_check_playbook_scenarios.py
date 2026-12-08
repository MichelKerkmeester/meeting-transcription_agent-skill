#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Check Playbook Scenarios Tests
# ───────────────────────────────────────────────────────────────
"""Tests for check_playbook_scenarios.py, run as a subprocess.

Every fixture is a small playbook and catalog built in a temporary folder. The
passing fixture holds two complete scenarios; each failing fixture is that same
fixture with one change, so a reported line can only come from that change.
"""
from __future__ import annotations

import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

CHECKER = Path(__file__).resolve().parent / "check_playbook_scenarios.py"

PLAYBOOK_FOLDER = "playbook"
CATALOG_FOLDER = "feature-catalog"
CATEGORY = "dictionary"
ROOT_NAME = "manual-testing-playbook.md"
GROUP_NAME = "Dictionary"
# The contract fixes the catalog link to ../../feature-catalog/<label>, so the catalog
# folder is the sibling of the playbook folder and carries that exact name.
SCENARIOS = (
    ("MUE-001", "Dictionary tags", "tags"),
    ("MUE-002", "Dictionary search", "search"),
)
EVIDENCE_LINE = "A screenshot of the screen after step 2."
SUMMARY = re.compile(r"scenarios=(\d+) entries=(\d+) violations=(\d+)")
PRIVATE_SENTENCES = (
    ("email", "An email from tester@example.com."),
    ("key", "The key sk-abcdefghij1234567890abcd."),
    ("home path", "A file under /Users/tester/Pictures."),
)
BANNED_SENTENCES = (
    ("sqlite3", "The run reads the sqlite3 store."),
    ("muesli.db", "The run reads the muesli.db store."),
    ("config.json", "The run edits the config.json file."),
    ("Application Support", "The run reads the Application Support folder."),
)


def write_file(path: Path, content: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return path


def scenario_path(base: Path, name: str) -> Path:
    return base / PLAYBOOK_FOLDER / CATEGORY / f"{name}.md"


def catalog_row(label: str) -> str:
    return f"| [`{label}`](../../{CATALOG_FOLDER}/{label}) | The catalog entry this scenario covers. |"


def metadata_block() -> str:
    return f"## 5. SOURCE METADATA\n\n- Group: {GROUP_NAME}\n"


def edit(path: Path, old: str, new: str) -> None:
    """Replace one exact piece of a fixture file, so a stale anchor fails loudly."""
    text = path.read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise AssertionError(f"fixture text does not hold {old!r} once: {path}")
    path.write_text(text.replace(old, new), encoding="utf-8")


def replace_every(path: Path, old: str, new: str) -> None:
    text = path.read_text(encoding="utf-8")
    if old not in text:
        raise AssertionError(f"fixture text does not hold {old!r}: {path}")
    path.write_text(text.replace(old, new), encoding="utf-8")


def remove_line(path: Path, line: str) -> None:
    lines = path.read_text(encoding="utf-8").splitlines()
    if lines.count(line) != 1:
        raise AssertionError(f"fixture text does not hold the line {line!r} once: {path}")
    lines.remove(line)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def catalog_entry_text(feature_name: str) -> str:
    return "\n".join(
        [
            "---",
            f"title: {feature_name}",
            "---",
            "",
            f"# {feature_name}",
            "",
            "The feature this entry describes.",
            "",
        ]
    )


def catalog_root_text() -> str:
    lines = [
        "# Feature Catalog",
        "",
        f"## {GROUP_NAME}",
        "",
        "| Feature | Entry |",
        "|---|---|",
    ]
    for _feature_id, feature_name, name in SCENARIOS:
        lines.append(f"| {feature_name} | [{CATEGORY}/{name}.md]({CATEGORY}/{name}.md) |")
    lines.append("")
    return "\n".join(lines)


def playbook_root_text() -> str:
    lines = [
        "# Manual Testing Playbook",
        "",
        "Run one scenario at a time on a fresh build.",
        "",
        f"## {GROUP_NAME}",
        "",
        "| Scenario | Feature |",
        "|---|---|",
    ]
    for feature_id, feature_name, name in SCENARIOS:
        lines.append(
            f"| [{feature_id} -- {feature_name}]({CATEGORY}/{name}.md) | {feature_name} |"
        )
    lines.append("")
    return "\n".join(lines)


def scenario_text(feature_id: str, feature_name: str, name: str) -> str:
    """A complete, safe scenario for one catalog entry."""
    label = f"{CATEGORY}/{name}.md"
    return "\n".join(
        [
            "---",
            f'title: "{feature_id} -- {feature_name}"',
            f'description: "Manual checks for {feature_name}."',
            "version: 1.0.0.0",
            "---",
            "",
            f"# {feature_id} -- {feature_name}",
            "",
            "## 1. OVERVIEW",
            "",
            f"Covers the {feature_name} feature from the dictionary screen.",
            "",
            "## 2. SCENARIO CONTRACT",
            "",
            "Needs: recording, permission",
            "",
            "Preconditions:",
            "",
            "- One build installed with the recording permission granted.",
            "",
            f"- Feature ID: {feature_id}",
            f"- Feature Name: {feature_name}",
            "- Scenario Objective: Prove the feature works on a fresh build.",
            "- Exact Prompt: `Show the dictionary screen and use the feature.`",
            "",
            "### Exact Command Sequence",
            "",
            "1. Open the dictionary screen.",
            "2. Use the feature once.",
            "3. Reopen the dictionary screen.",
            "",
            "### Expected Signals",
            "",
            "- Step 2: the screen shows the result.",
            "- Step 3: the result is still there.",
            "",
            "### Evidence",
            "",
            EVIDENCE_LINE,
            "",
            "### Pass/Fail Criteria",
            "",
            "- PASS when the result is still there after step 3.",
            "- FAIL when the screen shows nothing after step 2.",
            "",
            "### Failure Triage",
            "",
            "1. Reopen the dictionary screen and repeat step 2.",
            "",
            "## 3. TEST EXECUTION",
            "",
            "1. Launch the build and follow the steps above.",
            "- Undo: remove the fixture word.",
            "",
            "## 4. SOURCE FILES",
            "",
            "| File | Role |",
            "|---|---|",
            f"| [`{ROOT_NAME}`](../{ROOT_NAME}) | The playbook root. |",
            catalog_row(label),
            "",
            "## 5. SOURCE METADATA",
            "",
            f"- Group: {GROUP_NAME}",
            "",
        ]
    )


def build_playbook(base: Path) -> None:
    """Write the passing playbook and catalog under base."""
    catalog = base / CATALOG_FOLDER
    playbook = base / PLAYBOOK_FOLDER
    write_file(catalog / f"{CATALOG_FOLDER}.md", catalog_root_text())
    write_file(playbook / ROOT_NAME, playbook_root_text())
    for feature_id, feature_name, name in SCENARIOS:
        write_file(catalog / CATEGORY / f"{name}.md", catalog_entry_text(feature_name))
        write_file(
            playbook / CATEGORY / f"{name}.md",
            scenario_text(feature_id, feature_name, name),
        )


# Each case below is the passing fixture with one change.
def case_no_scenario(base: Path) -> None:
    """Check 1: a catalog entry with no scenario file of the same label."""
    write_file(
        base / CATALOG_FOLDER / CATEGORY / "voice-commands.md",
        catalog_entry_text("Dictionary voice commands"),
    )


def case_no_catalog_entry(base: Path) -> None:
    """Check 2: a scenario file whose label no catalog entry has."""
    write_file(
        base / PLAYBOOK_FOLDER / CATEGORY / "voice-commands.md",
        scenario_text("MUE-003", "Dictionary voice commands", "voice-commands"),
    )


def case_missing_section(base: Path) -> None:
    """Check 3: the SOURCE METADATA heading is gone."""
    remove_line(scenario_path(base, "tags"), "## 5. SOURCE METADATA")


def case_section_order(base: Path) -> None:
    """Check 4: all five sections are there, SOURCE METADATA first."""
    path = scenario_path(base, "tags")
    edit(path, metadata_block(), "")
    edit(path, "## 1. OVERVIEW", metadata_block() + "\n## 1. OVERVIEW")


def case_missing_need(base: Path) -> None:
    """Check 5: section 2 has no Needs line."""
    remove_line(scenario_path(base, "tags"), "Needs: recording, permission")


def case_unknown_need(base: Path) -> None:
    """Check 6: Needs names a value that is not allowed."""
    edit(scenario_path(base, "tags"), "Needs: recording, permission", "Needs: recording, telemetry")


def case_missing_preconditions(base: Path) -> None:
    """Check 7: section 2 has no Preconditions line with a bullet under it."""
    edit(
        scenario_path(base, "tags"),
        "Preconditions:\n\n- One build installed with the recording permission granted.\n\n",
        "",
    )


def case_missing_list_field(base: Path) -> None:
    """Check 8: the Scenario Objective list field is gone."""
    remove_line(
        scenario_path(base, "tags"),
        "- Scenario Objective: Prove the feature works on a fresh build.",
    )


def case_missing_heading_field(base: Path) -> None:
    """Check 8: the Failure Triage heading field is gone."""
    remove_line(scenario_path(base, "tags"), "### Failure Triage")


def case_empty_list_field(base: Path) -> None:
    """Check 9: the Feature Name list field holds nothing after the colon."""
    edit(scenario_path(base, "tags"), "- Feature Name: Dictionary tags", "- Feature Name:")


def case_empty_heading_field(base: Path) -> None:
    """Check 9: the Evidence heading field holds no line."""
    edit(scenario_path(base, "tags"), f"### Evidence\n\n{EVIDENCE_LINE}", "### Evidence")


def case_no_numbered_step(base: Path) -> None:
    """Check 10: the command sequence holds no numbered step."""
    edit(
        scenario_path(base, "tags"),
        "1. Open the dictionary screen.\n2. Use the feature once.\n3. Reopen the dictionary screen.\n",
        "Open the dictionary screen and use the feature once.\n",
    )


def case_no_fail_sentence(base: Path) -> None:
    """Check 11: the pass/fail block holds no FAIL when sentence."""
    edit(
        scenario_path(base, "tags"),
        "- FAIL when the screen shows nothing after step 2.",
        "- FAIL if the screen shows nothing after step 2.",
    )


def case_empty_fail_sentence(base: Path) -> None:
    """Check 11: the words stand there and say nothing."""
    edit(
        scenario_path(base, "tags"),
        "- FAIL when the screen shows nothing after step 2.",
        "- FAIL when ",
    )


def case_missing_id(base: Path) -> None:
    """Check 12: the frontmatter title does not start with the feature id."""
    edit(
        scenario_path(base, "tags"),
        'title: "MUE-001 -- Dictionary tags"',
        'title: "MUE-999 -- Dictionary tags"',
    )


def case_duplicate_id(base: Path) -> None:
    """Check 13: the second scenario carries the id of the first one."""
    replace_every(scenario_path(base, "search"), "MUE-002", "MUE-001")


def case_id_gap(base: Path) -> None:
    """Check 14: the first scenario is renumbered, so 001 is not used."""
    replace_every(scenario_path(base, "tags"), "MUE-001", "MUE-003")


def case_missing_catalog_link(base: Path) -> None:
    """Check 15: the scenario carries no link to its own catalog entry."""
    remove_line(scenario_path(base, "tags"), catalog_row(f"{CATEGORY}/tags.md"))


def case_broken_link(base: Path) -> None:
    """Check 16: the scenario links to a file that does not exist."""
    edit(
        scenario_path(base, "tags"),
        EVIDENCE_LINE,
        f"{EVIDENCE_LINE[:-1]}, stored beside [the guide](../docs/guide.md).",
    )


def case_evidence(base: Path, sentence: str) -> None:
    """Checks 17 to 19: the evidence sentence carries a value the playbook forbids."""
    edit(scenario_path(base, "tags"), EVIDENCE_LINE, sentence)


def checker_args(base: Path) -> list[str]:
    return [
        "--playbook",
        str(base / PLAYBOOK_FOLDER),
        "--catalog",
        str(base / CATALOG_FOLDER),
    ]


def run_checker(*args: str) -> tuple[int, list[str], str]:
    completed = subprocess.run(
        [sys.executable, "-I", str(CHECKER), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        check=False,
    )
    return completed.returncode, completed.stdout.splitlines(), completed.stderr


def summary_counts(line: str) -> tuple[int, int, int]:
    match = SUMMARY.fullmatch(line)
    if match is None:
        raise AssertionError(f"not a summary line: {line!r}")
    scenarios, entries, violations = (int(group) for group in match.groups())
    return scenarios, entries, violations


class CheckPlaybookScenariosTest(unittest.TestCase):
    def setUp(self) -> None:
        self._temp = tempfile.TemporaryDirectory()
        self.addCleanup(self._temp.cleanup)
        self.base = Path(self._temp.name)
        build_playbook(self.base)

    def fresh_base(self) -> Path:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        base = Path(temp.name)
        build_playbook(base)
        return base

    def assert_violation(self, base: Path, label: str, reason: str) -> None:
        code, lines, error = run_checker(*checker_args(base))
        self.assertTrue(lines, "expected a summary line")
        body = lines[:-1]
        found = [
            line for line in body if line.startswith(f"{label}: ") and line.endswith(reason)
        ]
        self.assertTrue(found, f"no {reason!r} line for {label}:\n" + "\n".join(lines))
        self.assertEqual(code, 1, error)
        self.assertEqual(summary_counts(lines[-1])[2], len(body), "\n".join(lines))

    def test_complete_playbook_passes_with_only_the_summary(self) -> None:
        code, lines, error = run_checker(*checker_args(self.base))
        self.assertEqual(lines, ["scenarios=2 entries=2 violations=0"])
        self.assertEqual(error, "")
        self.assertEqual(code, 0)

    def test_bad_arguments_exit_two_without_a_summary(self) -> None:
        plain_file = write_file(self.base / "plain.txt", "Not a folder.\n")
        cases = (
            (),
            ("--playbook", str(self.base / PLAYBOOK_FOLDER)),
            ("--catalog", str(self.base / CATALOG_FOLDER)),
            ("--playbook", str(plain_file), "--catalog", str(self.base / CATALOG_FOLDER)),
            ("--playbook", str(self.base / PLAYBOOK_FOLDER), "--catalog", str(plain_file)),
        )
        for args in cases:
            with self.subTest(args=args):
                code, lines, error = run_checker(*args)
                self.assertEqual(code, 2, error)
                self.assertTrue(error.strip(), "expected a message on standard error")
                self.assertFalse(
                    [line for line in lines if line.startswith("scenarios=")],
                    lines,
                )

    def test_catalog_entry_without_a_scenario_is_reported(self) -> None:
        case_no_scenario(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/voice-commands.md", "no scenario")

    def test_scenario_without_a_catalog_entry_is_reported(self) -> None:
        # The extra scenario cannot link to a catalog entry that does not exist, so
        # this fixture reports one no catalog entry line and one broken link line.
        case_no_catalog_entry(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/voice-commands.md", "no catalog entry")

    def test_missing_section_heading_is_reported(self) -> None:
        case_missing_section(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing section")

    def test_sections_out_of_order_are_reported(self) -> None:
        case_section_order(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "section order")

    def test_missing_needs_line_is_reported(self) -> None:
        case_missing_need(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing need")

    def test_unknown_need_value_is_reported(self) -> None:
        case_unknown_need(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "unknown need")

    def test_missing_preconditions_are_reported(self) -> None:
        case_missing_preconditions(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing preconditions")

    def test_missing_field_is_reported(self) -> None:
        for case in (case_missing_list_field, case_missing_heading_field):
            with self.subTest(case=case.__name__):
                base = self.fresh_base()
                case(base)
                self.assert_violation(base, f"{CATEGORY}/tags.md", "missing field")

    def test_empty_field_is_reported(self) -> None:
        for case in (case_empty_list_field, case_empty_heading_field):
            with self.subTest(case=case.__name__):
                base = self.fresh_base()
                case(base)
                self.assert_violation(base, f"{CATEGORY}/tags.md", "empty field")

    def test_command_sequence_without_a_numbered_step_is_reported(self) -> None:
        case_no_numbered_step(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "no numbered step")

    def test_pass_fail_block_without_a_fail_when_sentence_is_reported(self) -> None:
        case_no_fail_sentence(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "no FAIL when sentence")

    def test_fail_when_with_nothing_after_it_is_reported(self) -> None:
        case_empty_fail_sentence(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "no FAIL when sentence")

    def test_scenario_without_an_undo_line_is_reported(self) -> None:
        edit(scenario_path(self.base, "tags"), "- Undo: remove the fixture word.\n", "")
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing undo line")

    def test_title_that_does_not_start_with_the_id_is_reported(self) -> None:
        case_missing_id(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing id")

    def test_two_scenarios_with_the_same_id_are_reported(self) -> None:
        case_duplicate_id(self.base)
        # The contract asks for one line per file that carries the id.
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "duplicate id")
        self.assert_violation(self.base, f"{CATEGORY}/search.md", "duplicate id")

    def test_id_gap_below_the_highest_id_is_reported(self) -> None:
        case_id_gap(self.base)
        self.assert_violation(self.base, "playbook", "id gap")

    def test_missing_catalog_link_is_reported(self) -> None:
        case_missing_catalog_link(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "missing catalog link")

    def test_link_that_resolves_to_no_file_is_reported(self) -> None:
        case_broken_link(self.base)
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "broken link")

    def test_private_pattern_is_reported(self) -> None:
        for kind, sentence in PRIVATE_SENTENCES:
            with self.subTest(kind=kind):
                base = self.fresh_base()
                case_evidence(base, sentence)
                self.assert_violation(base, f"{CATEGORY}/tags.md", "private pattern")

    def test_banned_word_is_reported(self) -> None:
        for word, sentence in BANNED_SENTENCES:
            with self.subTest(word=word):
                base = self.fresh_base()
                case_evidence(base, sentence)
                self.assert_violation(base, f"{CATEGORY}/tags.md", "banned word")

    def test_leftover_placeholder_is_reported(self) -> None:
        case_evidence(self.base, "A screenshot @@TODO@@ of the screen after step 2.")
        self.assert_violation(self.base, f"{CATEGORY}/tags.md", "leftover placeholder")


if __name__ == "__main__":
    unittest.main()
