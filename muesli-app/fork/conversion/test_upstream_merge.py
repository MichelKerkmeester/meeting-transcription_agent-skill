#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: UPSTREAM MERGE TESTS
# ───────────────────────────────────────────────────────────────
"""Drive the upstream merge command line against synthetic releases.

Usage:
    python3 -I -m unittest test_upstream_merge.py

Each test builds an upstream git repository with a base commit and a
target commit, plus a forked tree with its pin file and rename map,
inside one temporary folder. The tool runs as a subprocess, so the tests
read only its command line, its exit status, its summary line and the
tree, map and report it produced.

Output:
    unittest progress lines and a final ok or failure count.

Exit status:
    0 when every test passes, 1 when one fails.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from dataclasses import dataclass
from pathlib import Path
from typing import Mapping, Sequence


TOOL_PATH = Path(__file__).with_name("upstream_merge.py")
LOGIC_DIFF_PATH = Path(__file__).with_name("logic_diff.py")

UPSTREAM_SOURCES = "native/MuesliNative/Sources"
TREE_SOURCES = "native/muesli-native/sources"

SUMMARY_PATTERN = re.compile(
    r"^merged=(\d+) conflicts=(\d+) added=(\d+) deleted=(\d+) renamed=(\d+) skipped=(\d+)$"
)
SUMMARY_NAMES = ("merged", "conflicts", "added", "deleted", "renamed", "skipped")

# No user or system git setting may reach a synthetic repository.
GIT_ENVIRONMENT = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}


@dataclass(frozen=True)
class SourceFile:
    """One file written into an upstream commit or into a tree."""

    content: bytes
    executable: bool = False


def _environment() -> dict[str, str]:
    """Return the current environment with every user git setting turned off."""
    return {**os.environ, **GIT_ENVIRONMENT}


def _as_source(value: str | bytes | SourceFile) -> SourceFile:
    """Normalize a file value to bytes and an executable flag."""
    if isinstance(value, SourceFile):
        return value
    if isinstance(value, str):
        return SourceFile(value.encode("utf-8"))
    return SourceFile(value)


def _set_executable(path: Path, executable: bool) -> None:
    """Give a file the execute bits or take them away."""
    path.chmod(0o755 if executable else 0o644)


def _write_files(root: Path, files: Mapping[str, str | bytes | SourceFile]) -> None:
    """Write a file map below a root, creating folders as needed."""
    for path, value in files.items():
        source = _as_source(value)
        target = root.joinpath(*path.split("/"))
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(source.content)
        _set_executable(target, source.executable)


def _clear_folder(root: Path) -> None:
    """Remove every file and folder below a root, leaving the git folder alone."""
    for current, directories, filenames in os.walk(root):
        directories[:] = [name for name in directories if name != ".git"]
        for name in filenames:
            (Path(current) / name).unlink()
    for current, _directories, _filenames in os.walk(root, topdown=False):
        current_path = Path(current)
        if ".git" in current_path.parts:
            continue
        for name in sorted(os.listdir(current_path)):
            candidate = current_path / name
            if name != ".git" and candidate.is_dir() and not any(candidate.iterdir()):
                candidate.rmdir()


def _git(repo: Path, *arguments: str) -> str:
    """Run one git command in a repository with every user setting disabled."""
    completed = subprocess.run(
        [
            "git",
            "-c",
            "user.name=t",
            "-c",
            "user.email=t@example.invalid",
            "-c",
            "commit.gpgsign=false",
            "-c",
            "core.fileMode=true",
            "-c",
            "core.autocrlf=false",
            "-C",
            str(repo),
            *arguments,
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="surrogateescape",
        check=False,
        env=_environment(),
    )
    if completed.returncode != 0:
        raise AssertionError(f"git {' '.join(arguments)} failed: {completed.stderr}")
    return completed.stdout


def _commit(repo: Path, files: Mapping[str, str | bytes | SourceFile], message: str) -> str:
    """Replace the worktree with the given files, commit them and return the commit id."""
    _clear_folder(repo)
    _write_files(repo, files)
    _git(repo, "add", "--all", "--force")
    _git(repo, "commit", "--quiet", "--allow-empty", "-m", message)
    return _git(repo, "rev-parse", "HEAD").strip()


def _snapshot(root: Path) -> dict[str, tuple[bytes, bool]]:
    """Record every file and folder below a root with its bytes and execute bit."""
    snapshot: dict[str, tuple[bytes, bool]] = {}
    for current, _directories, filenames in os.walk(root):
        current_path = Path(current)
        relative = current_path.relative_to(root)
        snapshot[relative.as_posix() + "/"] = (b"", False)
        for name in filenames:
            candidate = current_path / name
            snapshot[candidate.relative_to(root).as_posix()] = (
                candidate.read_bytes(),
                bool(candidate.stat().st_mode & 0o111),
            )
    return snapshot


def _read_records(path: Path) -> list[tuple[str, ...]]:
    """Read a report into one tuple of tab separated fields per line."""
    text = path.read_text(encoding="utf-8")
    return [tuple(line.split("\t")) for line in text.splitlines()]


def _sources_map(*pairs: tuple[str, str]) -> dict[str, str]:
    """Map the native folders and the named source files to their tree paths."""
    mapping = {
        "native/MuesliNative": "native/muesli-native",
        UPSTREAM_SOURCES: TREE_SOURCES,
    }
    for upstream_name, tree_name in pairs:
        mapping[f"{UPSTREAM_SOURCES}/{upstream_name}"] = f"{TREE_SOURCES}/{tree_name}"
    return mapping


class UpstreamMergeTests(unittest.TestCase):
    """Exercise the merge and the fidelity check from the command line."""

    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.upstream = self.root / "upstream"
        self.upstream.mkdir()
        _git(self.upstream, "init", "--quiet")
        self.tree = self.root / "tree"
        self.tree.mkdir()
        self.renames_path = self.root / "renames.json"
        self.report_path = self.root / "report.txt"
        self.base = ""
        self.target = ""
        self.target_files: dict[str, str | bytes | SourceFile] = {}

    def _build(
        self,
        base_files: Mapping[str, str | bytes | SourceFile],
        target_files: Mapping[str, str | bytes | SourceFile],
        tree_files: Mapping[str, str | bytes | SourceFile],
        renames: Mapping[str, str],
        *,
        remove: Sequence[str] = (),
    ) -> None:
        """Create the two upstream commits, the forked tree and its inputs."""
        self.base = _commit(self.upstream, base_files, "base release")
        self.target = _commit(self.upstream, target_files, "target release")
        self.target_files = dict(target_files)
        _write_files(self.tree, tree_files)
        self._write_renames(renames)
        pin = self.tree / "fork" / "UPSTREAM.json"
        if not pin.exists():
            pin.parent.mkdir(parents=True, exist_ok=True)
            pin.write_text(
                json.dumps({"remove": list(remove)}, indent=2) + "\n", encoding="utf-8"
            )

    def _write_renames(self, mapping: Mapping[str, str], path: Path | None = None) -> None:
        """Write a rename map in the shape the contract requires."""
        target = self.renames_path if path is None else path
        target.write_text(
            json.dumps(dict(mapping), indent=2, ensure_ascii=False, sort_keys=True) + "\n",
            encoding="utf-8",
        )

    def _read_renames(self) -> dict[str, str]:
        """Read the rename map back as a plain object."""
        value = json.loads(self.renames_path.read_text(encoding="utf-8"))
        self.assertIsInstance(value, dict)
        return value

    def _tree_path(self, relative: str) -> Path:
        """Return the path of a tree relative path inside the forked tree."""
        return self.tree.joinpath(*relative.split("/"))

    def _command(self, changes: Mapping[str, str | None] | None = None) -> list[str]:
        """Build the merge command line, applying the given option changes."""
        options: dict[str, str | None] = {
            "--upstream": str(self.upstream),
            "--base": self.base,
            "--target": self.target,
            "--tree": str(self.tree),
            "--renames": str(self.renames_path),
            "--report": str(self.report_path),
        }
        if changes is not None:
            options.update(changes)
        command = [sys.executable, "-I", str(TOOL_PATH)]
        for option, value in options.items():
            if value is not None:
                command.extend((option, value))
        return command

    def _run(self, command: Sequence[str]) -> subprocess.CompletedProcess[str]:
        """Run one command with the isolated git environment."""
        return subprocess.run(
            command,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="surrogateescape",
            check=False,
            env=_environment(),
        )

    def _merge(
        self, changes: Mapping[str, str | None] | None = None
    ) -> subprocess.CompletedProcess[str]:
        """Run one merge with the fixture inputs."""
        return self._run(self._command(changes))

    def _fidelity(self, expected: Path, actual: Path) -> subprocess.CompletedProcess[str]:
        """Run the fidelity check against the merge report of the fixture."""
        return self._run(
            [
                sys.executable,
                "-I",
                str(TOOL_PATH),
                "fidelity",
                "--expected",
                str(expected),
                "--actual",
                str(actual),
                "--report",
                str(self.report_path),
            ]
        )

    def _logic_delta(self, old_dir: Path, write_path: Path) -> str:
        """Write the folder delta of the tree against an upstream checkout."""
        result = self._run(
            [
                sys.executable,
                "-I",
                str(LOGIC_DIFF_PATH),
                "--old-dir",
                str(old_dir),
                "--new-dir",
                str(self.tree),
                "--renames",
                str(self.renames_path),
                "--write",
                str(write_path),
            ]
        )
        self.assertIn(result.returncode, (0, 1), result.stdout + result.stderr)
        self.assertTrue(write_path.exists(), "logic_diff.py wrote no delta file")
        return write_path.read_text(encoding="utf-8")

    def _checkout_at_target(self) -> Path:
        """Write the target release into a plain folder for folder comparisons."""
        checkout = self.root / "target-checkout"
        checkout.mkdir(parents=True, exist_ok=True)
        _write_files(checkout, self.target_files)
        return checkout

    def _counters(self, result: subprocess.CompletedProcess[str]) -> dict[str, int]:
        """Read the summary line of a finished run."""
        lines = result.stdout.splitlines()
        self.assertTrue(lines, "the tool printed no summary line")
        match = SUMMARY_PATTERN.match(lines[-1])
        self.assertIsNotNone(match, result.stdout + result.stderr)
        assert match is not None
        return {name: int(value) for name, value in zip(SUMMARY_NAMES, match.groups())}

    def _records(self) -> list[tuple[str, ...]]:
        """Read the report of the fixture, which a finished run must write."""
        self.assertTrue(self.report_path.exists(), "the tool wrote no report")
        return _read_records(self.report_path)

    def _state(self, extra: Sequence[Path] = ()) -> dict[str, object]:
        """Record the tree and the rename map so a run can prove it changed nothing."""
        state: dict[str, object] = {
            "tree": _snapshot(self.tree),
            "renames": self.renames_path.read_bytes(),
        }
        for path in extra:
            state[str(path)] = path.read_bytes() if path.exists() else None
        return state

    def test_modified_file_merges_cleanly(self) -> None:
        base_source = "struct AppState {\n    let first = 1\n    let second = 2\n}\n"
        tree_source = (
            "struct AppState {\n"
            "    // fork keeps its own note here\n"
            "    let first = 1\n"
            "    let second = 2\n"
            "}\n"
        )
        target_source = "struct AppState {\n    let first = 1\n    let second = 3\n}\n"
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppState.swift": target_source},
            {f"{TREE_SOURCES}/app-state.swift": tree_source},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8")
        self.assertIn("// fork keeps its own note here", merged)
        self.assertIn("    let second = 3", merged)
        self.assertNotIn("<<<<<<<", merged)
        self.assertIn(("rewrite", f"{TREE_SOURCES}/app-state.swift"), self._records())
        self.assertEqual(
            self._read_renames(), _sources_map(("AppState.swift", "app-state.swift"))
        )

    def test_modified_file_conflict_keeps_markers(self) -> None:
        base_source = "struct AppState {\n    let first = 1\n    let second = 2\n}\n"
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppState.swift":
             "struct AppState {\n    let first = 11\n    let second = 2\n}\n"},
            {f"{TREE_SOURCES}/app-state.swift":
             "struct AppState {\n    let first = 10\n    let second = 2\n}\n"},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 1, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8")
        self.assertIn("<<<<<<< fork", merged)
        self.assertIn("=======", merged)
        self.assertIn(">>>>>>> upstream", merged)
        self.assertIn("let first = 10", merged)
        self.assertIn("let first = 11", merged)
        self.assertIn(
            (
                "conflict",
                "merge",
                f"{UPSTREAM_SOURCES}/AppState.swift",
                f"{TREE_SOURCES}/app-state.swift",
                "1",
            ),
            self._records(),
        )

    def test_added_swift_file_takes_kebab_name_and_map_entry(self) -> None:
        base_files = {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n"}
        target_files = dict(base_files)
        target_files[f"{UPSTREAM_SOURCES}/NewFeature.swift"] = "let feature = true\n"
        mapping = _sources_map(("AppState.swift", "app-state.swift"))
        self._build(
            base_files,
            target_files,
            {f"{TREE_SOURCES}/app-state.swift": "let state = 0\n"},
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 1, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        tree_path = f"{TREE_SOURCES}/new-feature.swift"
        self.assertEqual(
            self._tree_path(tree_path).read_text(encoding="utf-8"), "let feature = true\n"
        )
        expected_map = dict(mapping)
        expected_map[f"{UPSTREAM_SOURCES}/NewFeature.swift"] = tree_path
        self.assertEqual(self._read_renames(), expected_map)
        records = self._records()
        self.assertIn(("added", tree_path), records)
        self.assertIn(("rewrite", tree_path), records)

    def test_added_swift_file_creates_native_folder_entry(self) -> None:
        base_files = {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n"}
        target_files = dict(base_files)
        target_files[f"{UPSTREAM_SOURCES}/ChartSupport/ChartRenderer.swift"] = (
            "struct ChartRenderer {\n    let value = 0\n}\n"
        )
        mapping = _sources_map(("AppState.swift", "app-state.swift"))
        self._build(
            base_files,
            target_files,
            {f"{TREE_SOURCES}/app-state.swift": "let state = 0\n"},
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 1, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        folder_path = f"{TREE_SOURCES}/chart-support"
        tree_path = f"{folder_path}/chart-renderer.swift"
        self.assertTrue(self._tree_path(tree_path).is_file())
        self.assertEqual(
            self._tree_path(tree_path).read_text(encoding="utf-8"),
            "struct ChartRenderer {\n    let value = 0\n}\n",
        )
        expected_map = dict(mapping)
        expected_map[f"{UPSTREAM_SOURCES}/ChartSupport"] = folder_path
        expected_map[f"{UPSTREAM_SOURCES}/ChartSupport/ChartRenderer.swift"] = tree_path
        self.assertEqual(self._read_renames(), expected_map)
        self.assertIn(("added", tree_path), self._records())

    def test_added_file_at_existing_tree_path_conflicts(self) -> None:
        base_files = {f"{UPSTREAM_SOURCES}/Other.swift": "let other = 0\n"}
        target_files = dict(base_files)
        target_files[f"{UPSTREAM_SOURCES}/AppState.swift"] = "let state = 1\n"
        mapping = _sources_map(("Other.swift", "other.swift"))
        self._build(
            base_files,
            target_files,
            {
                f"{TREE_SOURCES}/other.swift": "let other = 0\n",
                f"{TREE_SOURCES}/app-state.swift": "let forkState = 9\n",
            },
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 1, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        tree_path = f"{TREE_SOURCES}/app-state.swift"
        self.assertEqual(
            self._tree_path(tree_path).read_text(encoding="utf-8"), "let forkState = 9\n"
        )
        self.assertEqual(self._read_renames(), mapping)
        self.assertIn(
            ("conflict", "exists", f"{UPSTREAM_SOURCES}/AppState.swift", tree_path, "0"),
            self._records(),
        )

    def test_deleted_unchanged_file_is_removed(self) -> None:
        base_files = {
            f"{UPSTREAM_SOURCES}/Keep.swift": "let keep = 0\n",
            f"{UPSTREAM_SOURCES}/Old.swift": "let old = 0\n",
        }
        target_files = {f"{UPSTREAM_SOURCES}/Keep.swift": "let keep = 0\n"}
        mapping = _sources_map(("Keep.swift", "keep.swift"), ("Old.swift", "old.swift"))
        self._build(
            base_files,
            target_files,
            {
                f"{TREE_SOURCES}/keep.swift": "let keep = 0\n",
                f"{TREE_SOURCES}/old.swift": "let old = 0\n",
            },
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 0, "deleted": 1, "renamed": 0, "skipped": 0},
        )
        self.assertFalse(self._tree_path(f"{TREE_SOURCES}/old.swift").exists())
        self.assertTrue(self._tree_path(f"{TREE_SOURCES}/keep.swift").is_file())
        self.assertEqual(self._read_renames(), _sources_map(("Keep.swift", "keep.swift")))

    def test_deleted_file_changed_here_keeps_file(self) -> None:
        base_files = {
            f"{UPSTREAM_SOURCES}/Keep.swift": "let keep = 0\n",
            f"{UPSTREAM_SOURCES}/Old.swift": "let old = 1\n",
        }
        target_files = {f"{UPSTREAM_SOURCES}/Keep.swift": "let keep = 0\n"}
        mapping = _sources_map(("Keep.swift", "keep.swift"), ("Old.swift", "old.swift"))
        self._build(
            base_files,
            target_files,
            {
                f"{TREE_SOURCES}/keep.swift": "let keep = 0\n",
                f"{TREE_SOURCES}/old.swift": "let old = 42\n",
            },
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 1, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        tree_path = f"{TREE_SOURCES}/old.swift"
        self.assertEqual(self._tree_path(tree_path).read_text(encoding="utf-8"), "let old = 42\n")
        self.assertEqual(self._read_renames(), mapping)
        self.assertIn(
            ("conflict", "changed-here", f"{UPSTREAM_SOURCES}/Old.swift", tree_path, "0"),
            self._records(),
        )

    def test_renamed_file_moves_and_map_updates(self) -> None:
        base_source = (
            "struct AppStore {\n"
            "    let alpha = 1\n"
            "    let beta = 2\n"
            "    let gamma = 3\n"
            "    let delta = 4\n"
            "    let epsilon = 5\n"
            "    let zeta = 6\n"
            "}\n"
        )
        target_source = base_source.replace("let zeta = 6", "let zeta = 61")
        tree_source = "// fork note\n" + base_source
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppStore.swift": target_source},
            {f"{TREE_SOURCES}/app-state.swift": tree_source},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 1, "skipped": 0},
        )
        self.assertFalse(self._tree_path(f"{TREE_SOURCES}/app-state.swift").exists())
        tree_path = f"{TREE_SOURCES}/app-store.swift"
        merged = self._tree_path(tree_path).read_text(encoding="utf-8")
        self.assertIn("// fork note", merged)
        self.assertIn("let zeta = 61", merged)
        self.assertEqual(
            self._read_renames(),
            _sources_map(("AppStore.swift", "app-store.swift")),
        )
        records = self._records()
        self.assertIn(
            (
                "renamed",
                f"{UPSTREAM_SOURCES}/AppState.swift",
                f"{UPSTREAM_SOURCES}/AppStore.swift",
            ),
            records,
        )
        self.assertIn(("rewrite", tree_path), records)

    def test_binary_file_taken_from_target(self) -> None:
        upstream_path = "native/MuesliNative/Resources/Icon.bin"
        tree_path = "native/muesli-native/resources/Icon.bin"
        mapping = {
            "native/MuesliNative": "native/muesli-native",
            "native/MuesliNative/Resources": "native/muesli-native/resources",
            upstream_path: tree_path,
        }
        self._build(
            {upstream_path: b"\x00base"},
            {upstream_path: b"\x00target"},
            {tree_path: b"\x00base"},
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        self.assertEqual(self._tree_path(tree_path).read_bytes(), b"\x00target")
        records = self._records()
        self.assertNotIn(("rewrite", tree_path), records)
        self.assertEqual([record for record in records if record[0] == "folder-name"], [])

    def test_binary_file_changed_here_conflicts(self) -> None:
        upstream_path = "native/MuesliNative/Resources/Icon.bin"
        tree_path = "native/muesli-native/resources/Icon.bin"
        mapping = {
            "native/MuesliNative": "native/muesli-native",
            "native/MuesliNative/Resources": "native/muesli-native/resources",
            upstream_path: tree_path,
        }
        self._build(
            {upstream_path: b"\x00base"},
            {upstream_path: b"\x00target"},
            {tree_path: b"\x00fork"},
            mapping,
        )
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 1, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        self.assertEqual(self._tree_path(tree_path).read_bytes(), b"\x00fork")
        self.assertIn(
            ("conflict", "binary", upstream_path, tree_path, "0"),
            self._records(),
        )

    def test_executable_bit_follows_target(self) -> None:
        base_file = SourceFile(b"#!/bin/sh\necho one\n")
        target_file = SourceFile(b"#!/bin/sh\necho two\n", executable=True)
        self._build(
            {"tools/release.sh": base_file},
            {"tools/release.sh": target_file},
            {"tools/release.sh": base_file},
            {},
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path("tools/release.sh")
        self.assertEqual(merged.read_text(encoding="utf-8"), "#!/bin/sh\necho two\n")
        self.assertTrue(merged.stat().st_mode & 0o111)

    def test_skipped_fork_and_removed_paths_stay(self) -> None:
        base_files = {
            "fork/notes.md": "one\n",
            f"{UPSTREAM_SOURCES}/Private.swift": "let hidden = 1\n",
            f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n",
        }
        target_files = {
            "fork/notes.md": "two\n",
            f"{UPSTREAM_SOURCES}/Private.swift": "let hidden = 2\n",
            f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n",
        }
        mapping = _sources_map(
            ("Private.swift", "private.swift"), ("AppState.swift", "app-state.swift")
        )
        self._build(
            base_files,
            target_files,
            {
                "fork/notes.md": "one\n",
                f"{TREE_SOURCES}/private.swift": "let hidden = 1\n",
                f"{TREE_SOURCES}/app-state.swift": "let state = 0\n",
            },
            mapping,
            remove=[f"{UPSTREAM_SOURCES}/Private.swift"],
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 2},
        )
        self.assertEqual(
            self._tree_path("fork/notes.md").read_text(encoding="utf-8"), "one\n"
        )
        self.assertEqual(
            self._tree_path(f"{TREE_SOURCES}/private.swift").read_text(encoding="utf-8"),
            "let hidden = 1\n",
        )
        self.assertEqual(self._records(), [])
        self.assertEqual(self._read_renames(), mapping)

    def test_second_run_with_base_equal_target_changes_nothing(self) -> None:
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift":
             "let first = 1\nlet second = 2\nlet third = 3\n"},
            {
                f"{UPSTREAM_SOURCES}/AppState.swift":
                "let first = 11\nlet second = 2\nlet third = 3\n",
                f"{UPSTREAM_SOURCES}/Fresh.swift": "let fresh = 0\n",
            },
            {f"{TREE_SOURCES}/app-state.swift":
             "let first = 1\nlet second = 2\nlet third = 3\nlet forkLine = 1\n"},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        first = self._merge()
        self.assertEqual(first.returncode, 0, first.stdout + first.stderr)
        before = self._state()
        second = self._merge({"--base": self.target, "--target": self.target})
        self.assertEqual(second.returncode, 0, second.stdout + second.stderr)
        self.assertEqual(
            self._counters(second),
            {"merged": 0, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        self.assertEqual(
            second.stdout.splitlines()[-1],
            "merged=0 conflicts=0 added=0 deleted=0 renamed=0 skipped=0",
        )
        self.assertEqual(self.report_path.read_text(encoding="utf-8"), "")
        self.assertEqual(self._state(), before)

    def test_converted_comment_beside_untouched_line_merges(self) -> None:
        base_source = (
            "// Storage lives under native/MuesliNative/Sources in upstream.\n"
            "struct Feed {\n"
            "    let first = 1\n"
            "    let second = 2\n"
            "}\n"
        )
        tree_source = (
            "// Storage lives under native/muesli-native/sources in upstream.\n"
            "struct Feed {\n"
            "    let first = 1\n"
            "    let second = 2\n"
            "}\n"
        )
        target_source = (
            "// Storage lives under native/MuesliNative/Sources in upstream.\n"
            "struct Feed {\n"
            "    let first = 1\n"
            "    let second = 3\n"
            "}\n"
        )
        self._build(
            {f"{UPSTREAM_SOURCES}/Feed.swift": base_source},
            {f"{UPSTREAM_SOURCES}/Feed.swift": target_source},
            {f"{TREE_SOURCES}/feed.swift": tree_source},
            _sources_map(("Feed.swift", "feed.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path(f"{TREE_SOURCES}/feed.swift").read_text(encoding="utf-8")
        self.assertIn("// Storage lives under native/muesli-native/sources in upstream.", merged)
        self.assertIn("    let second = 3", merged)
        self.assertNotIn("native/MuesliNative", merged)
        self.assertNotIn("<<<<<<<", merged)

    def test_converted_comment_on_changed_line_conflicts(self) -> None:
        # The fork reworded the converted line too, so the rewritten base line
        # and the tree line differ and the upstream edit of that line clashes.
        base_source = (
            "// Storage lives under native/MuesliNative/Sources in upstream.\n"
            "let first = 1\n"
            "let second = 2\n"
        )
        tree_source = (
            "// Storage lives under native/muesli-native/sources in this fork.\n"
            "let first = 1\n"
            "let second = 2\n"
        )
        target_source = (
            "// Storage lives under native/MuesliNative/Sources for every release.\n"
            "let first = 1\n"
            "let second = 2\n"
        )
        self._build(
            {f"{UPSTREAM_SOURCES}/Feed.swift": base_source},
            {f"{UPSTREAM_SOURCES}/Feed.swift": target_source},
            {f"{TREE_SOURCES}/feed.swift": tree_source},
            _sources_map(("Feed.swift", "feed.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 1, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path(f"{TREE_SOURCES}/feed.swift").read_text(encoding="utf-8")
        self.assertIn("<<<<<<< fork", merged)
        self.assertIn(">>>>>>> upstream", merged)
        self.assertIn("// Storage lives under native/muesli-native/sources in this fork.", merged)
        self.assertIn("// Storage lives under native/muesli-native/sources in upstream.", merged)
        self.assertIn(
            "// Storage lives under native/muesli-native/sources for every release.", merged
        )
        self.assertIn(
            (
                "conflict",
                "merge",
                f"{UPSTREAM_SOURCES}/Feed.swift",
                f"{TREE_SOURCES}/feed.swift",
                "1",
            ),
            self._records(),
        )

    def test_bad_arguments_exit_two_and_change_nothing(self) -> None:
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n"},
            {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 1\n"},
            {f"{TREE_SOURCES}/app-state.swift": "let state = 0\n"},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        absent = self.root / "absent"
        bad_map = self.root / "bad-map.json"
        bad_map.write_text("[]\n", encoding="utf-8")
        cases = {
            "missing target": self._command({"--target": None}),
            "unknown option": self._command({"--bogus": "value"}),
            "upstream folder absent": self._command({"--upstream": str(absent)}),
            "tree folder absent": self._command({"--tree": str(absent)}),
            "unknown base ref": self._command({"--base": "no-such-ref"}),
            "unreadable rename map": self._command({"--renames": str(absent / "renames.json")}),
            "rename map not an object": self._command({"--renames": str(bad_map)}),
        }
        before = self._state()
        for name, command in cases.items():
            with self.subTest(case=name):
                result = self._run(command)
                self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
                self.assertNotIn("merged=", result.stdout)
                self.assertEqual(self._state(), before)
                self.assertFalse(self.report_path.exists())

    def test_missing_map_path_exits_two_and_change_nothing(self) -> None:
        mapping = _sources_map(("AppState.swift", "app-state.swift"))
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n"},
            {f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 1\n"},
            {f"{TREE_SOURCES}/app-state.swift": "let state = 0\n"},
            mapping,
        )
        broken_map = dict(mapping)
        broken_path = self.root / "broken-renames.json"
        broken_map[f"{UPSTREAM_SOURCES}/Ghost.swift"] = f"{TREE_SOURCES}/ghost.swift"
        self._write_renames(broken_map, broken_path)
        before = self._state([broken_path])
        result = self._merge({"--renames": str(broken_path)})
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertNotIn("merged=", result.stdout)
        self.assertEqual(self._state([broken_path]), before)
        self.assertFalse(self.report_path.exists())
        self.assertFalse(self._tree_path(f"{TREE_SOURCES}/ghost.swift").exists())

    def test_summary_line_and_report_records(self) -> None:
        app_state = (
            "struct AppState {\n"
            "    let alpha = 1\n"
            "    let beta = 2\n"
            "    let gamma = 3\n"
            "    let delta = 4\n"
            "    let epsilon = 5\n"
            "    let zeta = 6\n"
            "}\n"
        )
        app_state_target = app_state.replace("let zeta = 6", "let zeta = 7")
        app_state_tree = app_state.replace(
            "struct AppState {\n", "struct AppState {\n    // fork note\n"
        )
        keep_source = (
            "struct Store {\n"
            "    let alpha = 1\n"
            "    let beta = 2\n"
            "    let gamma = 3\n"
            "    let delta = 4\n"
            "    let epsilon = 5\n"
            "    let zeta = 6\n"
            "}\n"
        )
        store_target = keep_source.replace("let zeta = 6", "let zeta = 61")
        keep_tree = "// fork note\n" + keep_source
        conflict_source = "struct Conflict {\n    let alpha = 1\n    let beta = 2\n}\n"
        base_files = {
            f"{UPSTREAM_SOURCES}/AppState.swift": app_state,
            f"{UPSTREAM_SOURCES}/Old.swift": "let old = 1\n",
            f"{UPSTREAM_SOURCES}/Keep.swift": keep_source,
            f"{UPSTREAM_SOURCES}/Conflict.swift": conflict_source,
            "fork/notes.md": "one\n",
        }
        target_files = {
            f"{UPSTREAM_SOURCES}/AppState.swift": app_state_target,
            f"{UPSTREAM_SOURCES}/Store.swift": store_target,
            f"{UPSTREAM_SOURCES}/Conflict.swift": conflict_source.replace(
                "let beta = 2", "let beta = 21"
            ),
            f"{UPSTREAM_SOURCES}/Fresh.swift": "let fresh = true\n",
            "fork/notes.md": "two\n",
        }
        tree_files = {
            f"{TREE_SOURCES}/app-state.swift": app_state_tree,
            f"{TREE_SOURCES}/old.swift": "let old = 1\n",
            f"{TREE_SOURCES}/keep.swift": keep_tree,
            f"{TREE_SOURCES}/conflict.swift": conflict_source.replace(
                "let beta = 2", "let beta = 20"
            ),
            "fork/notes.md": "one\n",
        }
        mapping = _sources_map(
            ("AppState.swift", "app-state.swift"),
            ("Old.swift", "old.swift"),
            ("Keep.swift", "keep.swift"),
            ("Conflict.swift", "conflict.swift"),
        )
        self._build(base_files, target_files, tree_files, mapping)
        result = self._merge()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 1, "added": 1, "deleted": 1, "renamed": 1, "skipped": 1},
        )
        self.assertEqual(
            result.stdout.splitlines()[-1],
            "merged=1 conflicts=1 added=1 deleted=1 renamed=1 skipped=1",
        )
        records = self._records()
        self.assertIn(
            (
                "conflict",
                "merge",
                f"{UPSTREAM_SOURCES}/Conflict.swift",
                f"{TREE_SOURCES}/conflict.swift",
                "1",
            ),
            records,
        )
        self.assertIn(("added", f"{TREE_SOURCES}/fresh.swift"), records)
        self.assertIn(
            (
                "renamed",
                f"{UPSTREAM_SOURCES}/Keep.swift",
                f"{UPSTREAM_SOURCES}/Store.swift",
            ),
            records,
        )
        self.assertIn(("rewrite", f"{TREE_SOURCES}/app-state.swift"), records)
        self.assertIn(("rewrite", f"{TREE_SOURCES}/conflict.swift"), records)
        self.assertIn(("rewrite", f"{TREE_SOURCES}/fresh.swift"), records)
        self.assertIn(("rewrite", f"{TREE_SOURCES}/store.swift"), records)
        self.assertEqual([record for record in records if record[0] == "folder-name"], [])
        self.assertEqual([record for record in records if "fork/" in "\t".join(record)], [])
        self.assertEqual(
            self._read_renames(),
            {
                "native/MuesliNative": "native/muesli-native",
                UPSTREAM_SOURCES: TREE_SOURCES,
                f"{UPSTREAM_SOURCES}/AppState.swift": f"{TREE_SOURCES}/app-state.swift",
                f"{UPSTREAM_SOURCES}/Conflict.swift": f"{TREE_SOURCES}/conflict.swift",
                f"{UPSTREAM_SOURCES}/Fresh.swift": f"{TREE_SOURCES}/fresh.swift",
                f"{UPSTREAM_SOURCES}/Store.swift": f"{TREE_SOURCES}/store.swift",
            },
        )

    def test_writes_stay_inside_tree(self) -> None:
        self._build(
            {
                f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 0\n",
                f"{UPSTREAM_SOURCES}/Old.swift": "let old = 0\n",
            },
            {
                f"{UPSTREAM_SOURCES}/AppState.swift": "let state = 1\n",
                f"{UPSTREAM_SOURCES}/Fresh.swift": "let fresh = 0\n",
            },
            {
                f"{TREE_SOURCES}/app-state.swift": "let state = 0\n",
                f"{TREE_SOURCES}/old.swift": "let old = 0\n",
            },
            _sources_map(("AppState.swift", "app-state.swift"), ("Old.swift", "old.swift")),
        )
        beside = self.root / "beside"
        _write_files(beside, {"keep.txt": "keep\n", "nested/deep.txt": "deep\n"})
        beside_before = _snapshot(beside)
        upstream_before = _snapshot(self.upstream)
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self._counters(result)["merged"], 1)
        self.assertEqual(_snapshot(beside), beside_before)
        self.assertEqual(_snapshot(self.upstream), upstream_before)
        self.assertEqual(
            sorted(os.listdir(self.root)),
            ["beside", "renames.json", "report.txt", "tree", "upstream"],
        )

    def test_fork_folder_untouched(self) -> None:
        self._build(
            {"fork/notes.md": "one\n", "README.md": "one\n"},
            {"fork/notes.md": "two\n", "README.md": "two\n"},
            {"fork/notes.md": "one\n", "README.md": "one\n"},
            {},
        )
        fork_before = _snapshot(self.tree / "fork")
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 1},
        )
        self.assertEqual(_snapshot(self.tree / "fork"), fork_before)
        self.assertEqual(
            self._tree_path("README.md").read_text(encoding="utf-8"), "two\n"
        )
        self.assertEqual([record for record in self._records() if "fork/" in "\t".join(record)], [])

    def test_fidelity_catches_lost_change(self) -> None:
        app_state = "let first = 1\nlet second = 2\n"
        fork_source = "let base = 0\n"
        self._build(
            {
                f"{UPSTREAM_SOURCES}/AppState.swift": app_state,
                f"{UPSTREAM_SOURCES}/Fork.swift": fork_source,
            },
            {
                f"{UPSTREAM_SOURCES}/AppState.swift": "let first = 2\nlet second = 2\n",
                f"{UPSTREAM_SOURCES}/Fork.swift": fork_source,
            },
            {
                f"{TREE_SOURCES}/app-state.swift": app_state,
                f"{TREE_SOURCES}/fork.swift": "let base = 0\nlet forkOnly = 1\n",
            },
            _sources_map(("AppState.swift", "app-state.swift"), ("Fork.swift", "fork.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8"),
            "let first = 2\nlet second = 2\n",
        )
        self.assertEqual([record for record in self._records() if record[0] == "conflict"], [])
        checkout = self._checkout_at_target()
        expected_path = self.root / "expected.txt"
        expected_path.write_text(f"{UPSTREAM_SOURCES}/Fork.swift\n", encoding="utf-8")
        delta_path = self.root / "actual.txt"
        delta = self._logic_delta(checkout, delta_path)
        self.assertEqual(delta, f"{UPSTREAM_SOURCES}/Fork.swift\n")
        passing = self._fidelity(expected_path, delta_path)
        self.assertEqual(passing.returncode, 0, passing.stdout + passing.stderr)
        self.assertEqual(passing.stdout.splitlines()[-1], "fidelity=ok left=0")
        self._tree_path(f"{TREE_SOURCES}/app-state.swift").write_text(
            app_state, encoding="utf-8"
        )
        lost_path = self.root / "lost.txt"
        lost_delta = self._logic_delta(checkout, lost_path)
        self.assertIn(f"{UPSTREAM_SOURCES}/AppState.swift\n", lost_delta)
        failing = self._fidelity(expected_path, lost_path)
        self.assertEqual(failing.returncode, 1, failing.stdout + failing.stderr)
        self.assertIn(f"lost {UPSTREAM_SOURCES}/AppState.swift", failing.stdout.splitlines())
        self.assertEqual(failing.stdout.splitlines()[-1], "fidelity=failed lost=1")

    def test_fidelity_passes_after_upstream_rename(self) -> None:
        app_state = (
            "struct AppState {\n"
            "    let alpha = 1\n"
            "    let beta = 2\n"
            "    let gamma = 3\n"
            "    let delta = 4\n"
            "    let epsilon = 5\n"
            "    let zeta = 6\n"
            "}\n"
        )
        store_target = app_state.replace("let zeta = 6", "let zeta = 61")
        fork_source = "let base = 0\n"
        tree_app_state = app_state.replace(
            "    let beta = 2\n", "    let beta = 2\n    let forkFlag = true\n"
        )
        self._build(
            {
                f"{UPSTREAM_SOURCES}/AppState.swift": app_state,
                f"{UPSTREAM_SOURCES}/Fork.swift": fork_source,
            },
            {
                f"{UPSTREAM_SOURCES}/AppStore.swift": store_target,
                f"{UPSTREAM_SOURCES}/Fork.swift": fork_source,
            },
            {
                f"{TREE_SOURCES}/app-state.swift": tree_app_state,
                f"{TREE_SOURCES}/fork.swift": "let base = 0\nlet forkOnly = 1\n",
            },
            _sources_map(("AppState.swift", "app-state.swift"), ("Fork.swift", "fork.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 0, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 1, "skipped": 0},
        )
        self.assertTrue(self._tree_path(f"{TREE_SOURCES}/app-store.swift").is_file())
        self.assertFalse(self._tree_path(f"{TREE_SOURCES}/app-state.swift").exists())
        records = self._records()
        self.assertIn(
            (
                "renamed",
                f"{UPSTREAM_SOURCES}/AppState.swift",
                f"{UPSTREAM_SOURCES}/AppStore.swift",
            ),
            records,
        )
        self.assertEqual([record for record in records if record[0] == "conflict"], [])
        checkout = self._checkout_at_target()
        expected_path = self.root / "expected.txt"
        expected_path.write_text(
            f"{UPSTREAM_SOURCES}/AppState.swift\n{UPSTREAM_SOURCES}/Fork.swift\n",
            encoding="utf-8",
        )
        delta_path = self.root / "actual.txt"
        delta = self._logic_delta(checkout, delta_path)
        self.assertIn(f"{UPSTREAM_SOURCES}/AppStore.swift\n", delta)
        self.assertIn(f"{UPSTREAM_SOURCES}/Fork.swift\n", delta)
        passing = self._fidelity(expected_path, delta_path)
        self.assertEqual(passing.returncode, 0, passing.stdout + passing.stderr)
        self.assertEqual(passing.stdout.splitlines()[-1], "fidelity=ok left=0")
        self.assertEqual([line for line in passing.stdout.splitlines() if line.startswith("lost")], [])

    def test_native_path_in_changed_line_is_rewritten(self) -> None:
        base_source = 'let location = "unknown"\nlet value = 1\n'
        target_source = (
            f'let location = "{UPSTREAM_SOURCES}/AppState.swift"\nlet value = 1\n'
        )
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppState.swift": target_source},
            {f"{TREE_SOURCES}/app-state.swift": base_source},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self._counters(result)["merged"], 1)
        merged = self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8")
        self.assertIn(f'let location = "{TREE_SOURCES}/AppState.swift"', merged)
        self.assertNotIn("native/MuesliNative", merged)

    def test_native_path_in_unchanged_line_merges_clean(self) -> None:
        base_source = f'let root = "{UPSTREAM_SOURCES}"\nlet value = 1\n'
        tree_source = f'let root = "{TREE_SOURCES}"\nlet value = 1\n'
        target_source = f'let root = "{UPSTREAM_SOURCES}"\nlet value = 2\n'
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppState.swift": target_source},
            {f"{TREE_SOURCES}/app-state.swift": tree_source},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8")
        self.assertIn(f'let root = "{TREE_SOURCES}"', merged)
        self.assertIn("let value = 2", merged)
        self.assertNotIn("<<<<<<<", merged)

    def test_native_path_single_folder_name_stays(self) -> None:
        base_source = 'let module = "none"\nlet value = 1\n'
        target_source = 'let module = "MuesliNative"\nlet value = 1\n'
        self._build(
            {f"{UPSTREAM_SOURCES}/AppState.swift": base_source},
            {f"{UPSTREAM_SOURCES}/AppState.swift": target_source},
            {f"{TREE_SOURCES}/app-state.swift": base_source},
            _sources_map(("AppState.swift", "app-state.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self._counters(result)["merged"], 1)
        merged = self._tree_path(f"{TREE_SOURCES}/app-state.swift").read_text(encoding="utf-8")
        self.assertIn('let module = "MuesliNative"', merged)
        self.assertNotIn("muesli-native", merged)

    def test_native_path_license_file_stays(self) -> None:
        base_source = "Copyright\n\nFiles live under native/MuesliNative/Sources.\n"
        target_source = (
            "Copyright\n\nFiles live under native/MuesliNative/Sources.\nSecond line.\n"
        )
        # The map holds folder entries, so only the license rule can keep the path.
        keep = f"{UPSTREAM_SOURCES}/Keep.swift"
        self._build(
            {"LICENSE": base_source, keep: "let keep = 0\n"},
            {"LICENSE": target_source, keep: "let keep = 0\n"},
            {"LICENSE": base_source, f"{TREE_SOURCES}/keep.swift": "let keep = 0\n"},
            _sources_map(("Keep.swift", "keep.swift")),
        )
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            self._counters(result),
            {"merged": 1, "conflicts": 0, "added": 0, "deleted": 0, "renamed": 0, "skipped": 0},
        )
        merged = self._tree_path("LICENSE").read_text(encoding="utf-8")
        self.assertIn("native/MuesliNative/Sources", merged)
        self.assertNotIn("muesli-native", merged)
        self.assertEqual([record for record in self._records() if record[0] == "rewrite"], [])


    def test_case_only_rename_takes_the_new_spelling(self) -> None:
        # A disk that ignores case keeps the old name unless the old file goes first.
        text = "one\ntwo\nthree\nfour\nfive\n"
        self._build(
            {"docs/Notes/Readme.md": text},
            {"docs/notes/README.md": text},
            {"docs/Notes/Readme.md": text},
            {},
        )
        # Git on such a disk keeps the old name in its index, so the target is staged from empty.
        _git(self.upstream, "rm", "-r", "-q", "--cached", ".")
        self.target = _commit(self.upstream, {"docs/notes/README.md": text}, "case only")
        changes = _git(self.upstream, "diff", "--name-status", "-M", self.base, self.target)
        self.assertEqual(changes, "R100\tdocs/Notes/Readme.md\tdocs/notes/README.md\n")
        result = self._merge()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(os.listdir(self.tree / "docs"), ["notes"])
        self.assertEqual(os.listdir(self.tree / "docs" / "notes"), ["README.md"])
    def test_fidelity_reports_a_line_that_left_without_failing(self) -> None:
        # Upstream may take in what the fork had changed, so a line that left is no loss.
        expected = self.root / "expected.txt"
        actual = self.root / "actual.txt"
        expected.write_text("a/One.swift\na/Two.swift\n", encoding="utf-8")
        actual.write_text("a/One.swift\n", encoding="utf-8")
        self.report_path.write_text("", encoding="utf-8")
        result = self._fidelity(expected, actual)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "left a/Two.swift\nfidelity=ok left=1\n")


if __name__ == "__main__":
    unittest.main()
