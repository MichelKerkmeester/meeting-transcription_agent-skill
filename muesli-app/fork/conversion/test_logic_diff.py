#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: LOGIC DIFF TESTS
# ───────────────────────────────────────────────────────────────
"""Exercise logic-aware comparisons in temporary repositories and folders."""

from __future__ import annotations

import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path
from typing import Mapping


TOOL_PATH = Path(__file__).with_name("logic_diff.py")


def _bytes_map(files: Mapping[str, str | bytes]) -> dict[str, bytes]:
    return {
        path: value.encode("utf-8") if isinstance(value, str) else value
        for path, value in files.items()
    }


def _write_object(git_dir: Path, kind: str, data: bytes) -> str:
    payload = f"{kind} {len(data)}\0".encode("ascii") + data
    object_id = hashlib.sha1(payload).hexdigest()
    object_path = git_dir / "objects" / object_id[:2] / object_id[2:]
    object_path.parent.mkdir(parents=True, exist_ok=True)
    object_path.write_bytes(zlib.compress(payload))
    return object_id


def _tree_object(git_dir: Path, files: Mapping[str, bytes]) -> str:
    tree: dict[str, object] = {}
    for path, content in files.items():
        parts = path.split("/")
        current = tree
        for part in parts[:-1]:
            child = current.setdefault(part, {})
            if not isinstance(child, dict):
                raise AssertionError("file and directory paths overlap")
            current = child
        current[parts[-1]] = _write_object(git_dir, "blob", content)

    def store(node: dict[str, object]) -> str:
        entries: list[tuple[bytes, bytes]] = []
        for name, value in node.items():
            if isinstance(value, dict):
                mode = b"40000"
                object_id = store(value)
                sort_name = os.fsencode(name) + b"/"
            else:
                mode = b"100644"
                object_id = str(value)
                sort_name = os.fsencode(name)
            entry = mode + b" " + os.fsencode(name) + b"\0" + bytes.fromhex(object_id)
            entries.append((sort_name, entry))
        entries.sort(key=lambda pair: pair[0])
        return _write_object(git_dir, "tree", b"".join(entry for _, entry in entries))

    return store(tree)


def _commit_snapshot(repo: Path, files: Mapping[str, str | bytes], message: str) -> str:
    git_dir = repo / ".git"
    tree_id = _tree_object(git_dir, _bytes_map(files))
    body = (
        f"tree {tree_id}\n"
        "author Test <test@example.invalid> 0 +0000\n"
        "committer Test <test@example.invalid> 0 +0000\n"
        f"\n{message}\n"
    ).encode("utf-8")
    return _write_object(git_dir, "commit", body)


def _write_worktree(repo: Path, files: Mapping[str, str | bytes]) -> None:
    for current, directories, filenames in os.walk(repo):
        current_path = Path(current)
        directories[:] = [name for name in directories if name != ".git"]
        for filename in filenames:
            (current_path / filename).unlink()
    for path, content in _bytes_map(files).items():
        target = repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)


def _make_repo(root: Path, files: Mapping[str, str | bytes]) -> tuple[Path, str]:
    repo = root / "repo"
    subprocess.run(
        ["git", "init", "--quiet", "--object-format=sha1", str(repo)],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    base = _commit_snapshot(repo, files, "base")
    (repo / ".git" / "refs" / "heads").mkdir(parents=True, exist_ok=True)
    (repo / ".git" / "refs" / "heads" / "main").write_text(base + "\n", encoding="ascii")
    (repo / ".git" / "HEAD").write_text("ref: refs/heads/main\n", encoding="ascii")
    subprocess.run(
        ["git", "-C", str(repo), "read-tree", base],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    _write_worktree(repo, files)
    return repo, base


class LogicDiffTests(unittest.TestCase):
    def _run_repo(
        self,
        old_files: Mapping[str, str | bytes],
        new_files: Mapping[str, str | bytes],
        *,
        renames: Mapping[str, str] | None = None,
        paths: tuple[str, ...] = (),
    ) -> subprocess.CompletedProcess[str]:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            repo, base = _make_repo(root, old_files)
            _write_worktree(repo, new_files)
            command = [
                sys.executable,
                "-I",
                str(TOOL_PATH),
                "--repo",
                str(repo),
                "--base",
                base,
                "--worktree",
            ]
            for path in paths:
                command.extend(("--path", path))
            if renames is not None:
                rename_file = root / "renames.json"
                rename_file.write_text(json.dumps(renames), encoding="utf-8")
                command.extend(("--renames", str(rename_file)))
            return subprocess.run(command, text=True, encoding="utf-8", errors="surrogateescape",
                                  capture_output=True, check=False)

    def _logic_count(self, result: subprocess.CompletedProcess[str]) -> int:
        match = re.search(r"^logic_changes=(\d+) files_checked=(\d+)$", result.stdout, re.MULTILINE)
        self.assertIsNotNone(match, result.stdout + result.stderr)
        return int(match.group(1))

    def _files_checked(self, result: subprocess.CompletedProcess[str]) -> int:
        match = re.search(r"^logic_changes=(\d+) files_checked=(\d+)$", result.stdout, re.MULTILINE)
        self.assertIsNotNone(match, result.stdout + result.stderr)
        return int(match.group(2))

    def _assert_logic_change(self, old: str, new: str, path: str = "sample.swift") -> None:
        result = self._run_repo({path: old}, {path: new})
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertGreater(self._logic_count(result), 0)

    def _assert_no_logic_change(self, old: str, new: str, path: str) -> None:
        result = self._run_repo({path: old}, {path: new})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 0)

    def test_logic_empty_change_set_reports_zero(self) -> None:
        result = self._run_repo({}, {})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "logic_changes=0 files_checked=0\n")

    def test_logic_unknown_base_revision_reports_one_line(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            repo, _base = _make_repo(root, {"sample.swift": "let value = 1\n"})
            result = subprocess.run(
                [sys.executable, "-I", str(TOOL_PATH), "--repo", str(repo),
                 "--base", "missing-revision", "--worktree"],
                text=True,
                capture_output=True,
                check=False,
            )
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertEqual(len(result.stderr.splitlines()), 1, result.stderr)
        self.assertIn("unknown revision", result.stderr)
        self.assertIn("missing-revision", result.stderr)

    def test_logic_large_generated_swift_comment_line_is_ignored(self) -> None:
        old = "".join(f"let value{index} = {index}\n" for index in range(16000))
        new = "// generated header\n" + old
        self.assertEqual(len(old.splitlines()), 16000)
        self.assertEqual(len(new.splitlines()), 16001)
        result = self._run_repo({"Generated.swift": old}, {"Generated.swift": new})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "logic_changes=0 files_checked=1\n")

    def test_logic_head_revision_mode(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            old_files = {"sample.swift": "let value = 1\n"}
            new_files = {"sample.swift": "let value = 2\n"}
            repo, base = _make_repo(root, old_files)
            head = _commit_snapshot(repo, new_files, "head")
            result = subprocess.run(
                [sys.executable, "-I", str(TOOL_PATH), "--repo", str(repo), "--base", base,
                 "--head", head],
                text=True,
                capture_output=True,
                check=False,
            )
            self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
            self.assertEqual(self._logic_count(result), 1)

    def test_logic_mutant_comment_becomes_code(self) -> None:
        self._assert_logic_change("// let value = 2\n", "let value = 2\n")

    def test_logic_mutant_code_becomes_comment(self) -> None:
        self._assert_logic_change("let value = 2\n", "// let value = 2\n")

    def test_logic_mutant_multiline_string_edit(self) -> None:
        self._assert_logic_change('let value = """first\nsecond"""\n',
                                  'let value = """first\nchanged"""\n')

    def test_logic_mutant_raw_string_edit(self) -> None:
        self._assert_logic_change('let value = ###"first // text"###\n',
                                  'let value = ###"changed // text"###\n')

    def test_logic_mutant_comment_marker_added_inside_string(self) -> None:
        self._assert_logic_change('let value = "text"\n', 'let value = "text //"\n')

    def test_logic_mutant_interpolation_edit_with_nested_strings(self) -> None:
        self._assert_logic_change(
            r'let value = "result: \(call(")", nested((x))))"' + "\n",
            r'let value = "result: \(call(")", nested((y))))"' + "\n",
        )

    def test_logic_mutant_operator_change(self) -> None:
        self._assert_logic_change("if first == second { run() }\n",
                                  "if first != second { run() }\n")

    def test_logic_mutant_declaration_order_change(self) -> None:
        self._assert_logic_change("let first = 1\nlet second = 2\n",
                                  "let second = 2\nlet first = 1\n")

    def test_logic_mutant_comment_inside_heredoc(self) -> None:
        old = "#!/bin/sh\ncat <<EOF\nvalue\nEOF\n"
        new = "#!/bin/sh\ncat <<EOF\nvalue\n# inserted\nEOF\n"
        result = self._run_repo({"sample.sh": old}, {"sample.sh": new})
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertGreater(self._logic_count(result), 0)

    def test_logic_mutant_python_docstring_change(self) -> None:
        self._assert_logic_change('"""first description"""\nvalue = 1\n',
                                  '"""changed description"""\nvalue = 1\n', "sample.py")

    def test_logic_swift_comment_only_change(self) -> None:
        self._assert_no_logic_change("let value = 1 /* old */\n", "let value = 1 /* new */\n",
                                     "sample.swift")

    def test_logic_swift_whitespace_only_change(self) -> None:
        self._assert_no_logic_change("let value = 1\nprint(value)\n",
                                     "  let value = 1\n    print(value)\n", "sample.swift")

    def test_logic_swift_moved_trailing_comment(self) -> None:
        self._assert_no_logic_change("let value = 1 // note\nprint(value)\n",
                                     "// note\nlet value = 1\nprint(value)\n", "sample.swift")

    def test_logic_swift_inserted_header(self) -> None:
        header = "// ───────────────────────────────────────────────────────────────\n"
        header += "// MODULE: Sample\n// ───────────────────────────────────────────────────────────────\n"
        self._assert_no_logic_change("let value = 1\n", header + "let value = 1\n", "sample.swift")

    def test_logic_shell_comment_only_change(self) -> None:
        self._assert_no_logic_change("#!/bin/sh\necho value # old\n",
                                     "#!/bin/sh\necho value # new\n# added\n", "sample.sh")

    def test_logic_shell_whitespace_only_change(self) -> None:
        self._assert_logic_change("#!/bin/sh\nprintf '%s\\n' value\n",
                                  "#!/bin/sh\nprintf   '%s\\n'   value\n", "sample.sh")

    def test_logic_shell_moved_trailing_comment(self) -> None:
        self._assert_logic_change("#!/bin/sh\necho value # note\n",
                                  "#!/bin/sh\n# note\necho value\n", "sample.sh")

    def _run_sample_folder_diff(self, mutate=None):
        from pathlib import Path
        import shutil
        import subprocess
        import sys
        import tempfile

        root = Path(__file__).resolve().parent
        with tempfile.TemporaryDirectory() as temporary_directory:
            temporary_root = Path(temporary_directory)
            old_dir = temporary_root / "old"
            new_dir = temporary_root / "new"
            shutil.copytree(root / "testdata" / "samples", old_dir)
            shutil.copytree(root / "testdata" / "samples", new_dir)
            if mutate is not None:
                mutate(old_dir, new_dir)
            result = subprocess.run(
                [
                    sys.executable,
                    "-I",
                    str(root / "logic_diff.py"),
                    "--old-dir",
                    str(old_dir),
                    "--new-dir",
                    str(new_dir),
                ],
                capture_output=True,
                text=True,
                check=False,
            )
            return result

    def _run_folder_files(
        self,
        old_files: Mapping[str, str | bytes],
        new_files: Mapping[str, str | bytes],
        options: tuple[str, ...] = (),
    ) -> subprocess.CompletedProcess[str]:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            old_dir, new_dir = root / "old", root / "new"
            old_dir.mkdir()
            new_dir.mkdir()
            for base, files in ((old_dir, old_files), (new_dir, new_files)):
                for path, value in files.items():
                    target = base / path
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(value.encode("utf-8") if isinstance(value, str) else value)
            return subprocess.run(
                [sys.executable, "-I", str(TOOL_PATH), "--old-dir", str(old_dir),
                 "--new-dir", str(new_dir), *options],
                text=True,
                capture_output=True,
                check=False,
            )

    def test_folder_mode_finds_pin_file_under_fork(self) -> None:
        result = self._run_folder_files(
            {"scripts/ci.sh": "echo ci\n", "skills/agent/run.sh": "echo run\n", "app.swift": "let a = 1\n"},
            {"app.swift": "let a = 1\n", "fork/UPSTREAM.json": '{"remove": ["scripts/ci.sh", "skills"]}'},
        )
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.returncode, 0)

    def test_logic_shell_samples_equal_themselves_in_folder_mode(self) -> None:
        result = self._run_sample_folder_diff()
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")

    def test_logic_shell_three_line_header_after_first_line_is_ignored(self) -> None:
        def add_header(old_dir, new_dir):
            sample = "build_mlx_test_metallib.sh"
            target = new_dir / sample
            lines = target.read_text().splitlines(keepends=True)
            self.assertGreaterEqual(len(lines), 1)
            if not lines[0].endswith("\n"):
                lines[0] += "\n"
            lines[1:1] = ["# header one\n", "# header two\n", "# header three\n"]
            target.write_text("".join(lines))

        result = self._run_sample_folder_diff(add_header)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")

    def test_logic_shell_changed_comment_line_is_ignored(self) -> None:
        def change_comment(old_dir, new_dir):
            sample = "run_ci_test_shard.sh"
            target = new_dir / sample
            lines = target.read_text().splitlines(keepends=True)
            comment_index = next(
                index
                for index, line in enumerate(lines[1:], start=1)
                if line.lstrip().startswith("#") and not line.lstrip().startswith("#!")
            )
            lines[comment_index] = "# changed comment\n"
            target.write_text("".join(lines))

        result = self._run_sample_folder_diff(change_comment)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "")

    def test_logic_shell_comment_inserted_inside_heredoc_is_a_logic_change(self) -> None:
        def add_heredoc_mutant(old_dir, new_dir):
            old_file = old_dir / "heredoc_mutant.sh"
            new_file = new_dir / "heredoc_mutant.sh"
            old_file.write_text("#!/bin/sh\ncat <<'EOF'\npayload\nEOF\n")
            new_file.write_text("#!/bin/sh\ncat <<'EOF'\n# inserted\npayload\nEOF\n")

        result = self._run_sample_folder_diff(add_heredoc_mutant)
        self.assertEqual(result.returncode, 1)
        self.assertIn("heredoc_mutant.sh", result.stdout.splitlines())

    def test_logic_shell_inserted_header(self) -> None:
        header = "#!/bin/sh\n# ───────────────────────────────────────────────────────────────\n"
        header += "# COMPONENT: SAMPLE\n# ───────────────────────────────────────────────────────────────\n"
        self._assert_no_logic_change("#!/bin/sh\necho value\n", header + "echo value\n", "sample.sh")

    def test_logic_python_comment_only_change(self) -> None:
        self._assert_no_logic_change('"""module docs"""\nvalue = 1  # old\n',
                                     '"""module docs"""\nvalue = 1  # new\n# added\n', "sample.py")

    def test_logic_python_whitespace_only_change(self) -> None:
        self._assert_no_logic_change("value = 1\nprint(value)\n",
                                     "value=1\nprint( value )\n", "sample.py")

    def test_logic_python_moved_trailing_comment(self) -> None:
        self._assert_no_logic_change('"""module docs"""\nvalue = 1  # note\n',
                                     '"""module docs"""\n# note\nvalue = 1\n', "sample.py")

    def test_logic_python_inserted_header(self) -> None:
        header = "# ───────────────────────────────────────────────────────────────\n"
        header += "# MODULE: Sample\n# ───────────────────────────────────────────────────────────────\n"
        old = '"""module docs"""\nvalue = 1\n'
        new = header + old
        self._assert_no_logic_change(old, new, "sample.py")

    def test_logic_swift_nested_comments_raw_hashes_and_regex(self) -> None:
        old = (
            'let text = ###"""before // text \\###(call(" ) ", nested((x)))) after"""###\n'
            'let pattern = #/foo\\/bar/#\n/* outer /* nested */ old */\n'
        )
        new = old.replace("nested */ old", "nested */ changed")
        self._assert_no_logic_change(old, new, "sample.swift")

    def test_logic_renames_accept_mapped_filename_string(self) -> None:
        result = self._run_repo(
            {"OldView.swift": 'let source = "OldView.swift"\n'},
            {"new-view.swift": 'let source = "new-view.swift"\n'},
            renames={"OldView.swift": "new-view.swift"},
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 0)

    def test_logic_folder_write_saves_difference_list(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            old_dir = root / "old"
            new_dir = root / "new"
            old_dir.mkdir()
            new_dir.mkdir()
            (old_dir / "source.swift").write_text("let value = 1\n", encoding="utf-8")
            (new_dir / "source.swift").write_text("let value = 2\n", encoding="utf-8")
            output_file = root / "differences.txt"
            result = subprocess.run(
                [sys.executable, "-I", str(TOOL_PATH), "--old-dir", str(old_dir),
                 "--new-dir", str(new_dir), "--write", str(output_file)],
                text=True,
                capture_output=True,
                check=False,
            )
            self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
            self.assertEqual(result.stdout, "source.swift\n")
            self.assertEqual(output_file.read_text(encoding="utf-8"), "source.swift\n")

    def test_logic_folder_expect_reports_delta(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            old_dir = root / "old"
            new_dir = root / "new"
            old_dir.mkdir()
            new_dir.mkdir()
            (old_dir / "source.swift").write_text("let value = 1\n", encoding="utf-8")
            (new_dir / "source.swift").write_text("let value = 2\n", encoding="utf-8")
            expected = root / "expected.txt"
            expected.write_text("other.swift\n", encoding="utf-8")
            command = [sys.executable, "-I", str(TOOL_PATH), "--old-dir", str(old_dir),
                       "--new-dir", str(new_dir), "--expect", str(expected)]
            changed = subprocess.run(command, text=True, capture_output=True, check=False)
            self.assertEqual(changed.returncode, 1, changed.stdout + changed.stderr)
            self.assertIn("expected-only other.swift\n", changed.stdout)
            self.assertIn("actual-only source.swift\n", changed.stdout)
            self.assertTrue(changed.stdout.endswith("delta=changed\n"))
            expected.write_text("source.swift\n", encoding="utf-8")
            same = subprocess.run(command, text=True, capture_output=True, check=False)
            self.assertEqual(same.returncode, 0, same.stdout + same.stderr)
            self.assertTrue(same.stdout.endswith("delta=same files=1\n"))


    def test_logic_c_character_literals_and_extensions(self) -> None:
        for path in ("sample.c", "sample.m", "sample.h"):
            with self.subTest(path=path):
                self._assert_logic_change("int c = '//'; int x = 1;\n",
                                          "int c = '//'; int x = 2;\n", path)

    def test_logic_c_quotes_inside_character_literals(self) -> None:
        self._assert_no_logic_change("char q = '\"'; /* old */ int x = 1;\n",
                                     "char q = '\"'; /* new */ int x = 1;\n", "sample.c")
        self._assert_no_logic_change("char p = '/*'; int x = 1;\n",
                                     "char p = '/*'; int x = 1;\n/* tail */\n", "sample.c")

    def test_logic_c_block_comments_do_not_nest(self) -> None:
        self._assert_no_logic_change("/* a /* b */\nint x = 1;\n",
                                     "/* changed /* b */\nint x = 1;\n", "sample.c")

    def test_logic_c_backslash_newline_is_a_token(self) -> None:
        self._assert_logic_change("#define V a\\\nb\n", "#define V a\\\n b\n", "sample.c")

    def test_logic_c_line_comment_splices_before_comment_scanning(self) -> None:
        self._assert_no_logic_change("// note \\\nint x = 1;\n",
                                     "// note \\\nint x = 2;\n", "sample.c")

    def test_logic_swift_line_break_affects_operator_fixity(self) -> None:
        self._assert_logic_change("let x = a - b\n", "let x = a\n-b\n", "sample.swift")
        self._assert_logic_change("let x = a -b\n", "let x = a - b\n", "sample.swift")

    def test_logic_rename_does_not_allow_a_bare_stem(self) -> None:
        result = self._run_repo(
            {"sample.swift": 'let label = "Models"\n'},
            {"sample.swift": 'let label = "models"\n'},
            renames={"Models.swift": "models.swift"},
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 1)

    def test_logic_rename_does_not_rewrite_interpolation_code(self) -> None:
        result = self._run_repo(
            {"sample.swift": 'let label = "\\(Models.count)"\n'},
            {"sample.swift": 'let label = "\\(models.count)"\n'},
            renames={"Models.swift": "models.swift"},
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)

    def test_logic_rename_chains_are_single_pass_and_deterministic(self) -> None:
        result = self._run_repo(
            {"sample.swift": 'let path = "a/x.swift"\n'},
            {"sample.swift": 'let path = "c/x.swift"\n'},
            renames={"a/x.swift": "b/x.swift", "b/x.swift": "c/x.swift"},
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 1)

    def test_logic_shell_escaped_space_keeps_hash_in_argument(self) -> None:
        self._assert_logic_change("#!/bin/sh\necho a\\ #b\n",
                                  "#!/bin/sh\necho a\\ #c\n", "sample.sh")

    def test_logic_shell_multiline_quote_rejects_inserted_comment(self) -> None:
        self._assert_logic_change('#!/bin/sh\necho "one\ntwo"\n',
                                  '#!/bin/sh\necho "one\n# injected\ntwo"\n', "sample.sh")

    def test_logic_shell_arithmetic_shift_is_not_a_heredoc(self) -> None:
        self._assert_no_logic_change("#!/bin/sh\necho $(( 1 << 2 ))\n# old\n",
                                     "#!/bin/sh\necho $(( 1 << 2 ))\n# new\n", "sample.sh")

    def test_logic_shell_even_trailing_backslashes_do_not_continue(self) -> None:
        self._assert_no_logic_change("#!/bin/sh\necho foo\\\\\n",
                                     "#!/bin/sh\necho foo\\\\\n# note\n", "sample.sh")

    def test_logic_shell_comments_after_operators_are_comments(self) -> None:
        for operator in (";", "|", "&&", "(", ")"):
            with self.subTest(operator=operator):
                self._assert_no_logic_change(f"#!/bin/sh\necho a{operator}#old\n",
                                             f"#!/bin/sh\necho a{operator}#new\n", "sample.sh")

    def test_logic_shell_rename_applies_to_comments_and_heredocs(self) -> None:
        result = self._run_repo(
            {"sample.sh": "#!/bin/sh\n# see OldView.swift\n"},
            {"sample.sh": "#!/bin/sh\n# see new-view.swift\n"},
            renames={"src/OldView.swift": "src/new-view.swift"},
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        result = self._run_repo(
            {"sample.sh": "#!/bin/sh\ncat <<EOF\nOld.swift\nEOF\n"},
            {"sample.sh": "#!/bin/sh\ncat <<EOF\nNew.swift\nEOF\n"},
            renames={"Old.swift": "New.swift"},
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_logic_identical_malformed_files_are_not_parsed(self) -> None:
        result = self._run_folder_files(
            {"bad.swift": 'let x = "unfinished\n', "bad.py": "def f(:\n"},
            {"bad.swift": 'let x = "unfinished\n', "bad.py": "def f(:\n"},
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "")

    def test_logic_changed_malformed_file_is_reported_and_comparison_continues(self) -> None:
        result = self._run_folder_files(
            {"bad.py": "def f():\n    pass\n", "bad_both.py": "def f(:\n",
             "changed.swift": "let x = 1\n"},
            {"bad.py": "def f(:\n", "bad_both.py": "def g(:\n",
             "changed.swift": "let x = 2\n"},
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("bad.py\n", result.stdout)
        self.assertIn("bad_both.py\n", result.stdout)
        self.assertIn("changed.swift\n", result.stdout)
        self.assertIn("cannot parse Python source", result.stderr)

    def test_logic_ignored_new_worktree_code_file_is_checked(self) -> None:
        result = self._run_repo(
            {".gitignore": "Generated.swift\n", "tracked.swift": "let value = 1\n"},
            {".gitignore": "Generated.swift\n", "tracked.swift": "let value = 1\n",
             "Generated.swift": "let value = 2\n"},
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("only-new Generated.swift\n", result.stdout)
        self.assertEqual(self._logic_count(result), 1)
        self.assertEqual(self._files_checked(result), 1)

    def test_logic_repo_path_filter_and_files_checked(self) -> None:
        result = self._run_repo(
            {"one.swift": "let x = 1\n", "two.swift": "let y = 1\n"},
            {"one.swift": "let x = 2\n", "two.swift": "let y = 2\n"},
            paths=("one.swift",),
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 1)
        self.assertEqual(self._files_checked(result), 1)
        self.assertIn("one.swift\n", result.stdout)
        self.assertNotIn("two.swift\n", result.stdout)

    def test_logic_repo_only_old_and_only_new_paths(self) -> None:
        result = self._run_repo({"old.swift": "let x = 1\n"},
                                {"new.swift": "let y = 1\n"})
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("only-old old.swift\n", result.stdout)
        self.assertIn("only-new new.swift\n", result.stdout)
        self.assertEqual(self._logic_count(result), 2)
        self.assertEqual(self._files_checked(result), 2)

    def test_logic_non_utf8_code_content_is_a_change_with_reason(self) -> None:
        result = self._run_folder_files({"source.c": b"\x00\xff"}, {"source.c": b"\x00\xfe"})
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("source.c\n", result.stdout)
        self.assertIn("cannot decode source.c", result.stderr)

    def test_logic_upstream_remove_and_ignored_folders_are_skipped(self) -> None:
        config = json.dumps({"remove": ["removed.swift"]})
        old = {"UPSTREAM.json": config, "removed.swift": "let x = 1\n",
               "fork/ignored.swift": "let x = 1\n", "nested/.git/ignored.swift": "let x = 1\n",
               "kept.swift": "let x = 1\n"}
        new = {**old, "removed.swift": "let x = 2\n", "fork/ignored.swift": "let x = 2\n",
               "nested/.git/ignored.swift": "let x = 2\n"}
        result = self._run_folder_files(old, new)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "")

    def test_logic_non_utf8_git_path_is_handled(self) -> None:
        path = os.fsdecode(b"bad_\xff.swift")
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            repo, base = _make_repo(root, {})
            head = _commit_snapshot(repo, {path: "let x = 2\n"}, "head")
            result = subprocess.run(
                [sys.executable, "-I", str(TOOL_PATH), "--repo", str(repo), "--base", base,
                 "--head", head],
                text=True,
                encoding="utf-8",
                errors="surrogateescape",
                capture_output=True,
                check=False,
            )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(self._logic_count(result), 1)


    def test_logic_bare_regex_whitespace_edit_is_a_change(self) -> None:
        self._assert_logic_change("let pattern = /a b/\n", "let pattern = /a  b/\n")
        self._assert_logic_change(
            "let found = text.firstMatch(of: /x y/)\n",
            "let found = text.firstMatch(of: /x   y/)\n",
        )

    def test_logic_division_is_not_read_as_a_regex(self) -> None:
        self._assert_no_logic_change(
            "let share = total / parts / 2\nlet half = (total) / 2 + rest / 3\n",
            "// A note\nlet share = total  /  parts  /  2\nlet half = (total) / 2 + rest / 3\n",
            "sample.swift",
        )

    def test_logic_folder_mode_prints_paths_without_a_totals_line(self) -> None:
        result = self._run_folder_files(
            {"sample.swift": "let value = 1\n"}, {"sample.swift": "let value = 2\n"}
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertEqual(result.stdout, "sample.swift\n")


class SwiftEscapedBackslashTests(unittest.TestCase):
    def _assert_tokenizes_and_ignores_comment(self, source: str) -> None:
        import pathlib
        import subprocess
        import sys
        import tempfile

        from logic_diff import compare_source, swift_tokens

        tokens = swift_tokens(source)
        self.assertTrue(any(token.kind == "string" for token in tokens))

        script = pathlib.Path(__file__).with_name("logic_diff.py")
        with tempfile.TemporaryDirectory() as temp_dir:
            root = pathlib.Path(temp_dir)
            old_dir = root / "old"
            new_dir = root / "new"
            old_dir.mkdir()
            new_dir.mkdir()
            (old_dir / "sample.swift").write_text(source)
            (new_dir / "sample.swift").write_text("// comment-only change\n" + source)
            result = subprocess.run(
                [sys.executable, "-I", str(script), "--old-dir", str(old_dir),
                 "--new-dir", str(new_dir)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertFalse(
                compare_source(source.encode(), ("// comment-only change\n" + source).encode(),
                               "sample.swift", {})
            )

    def test_swift_escaped_backslash_in_character_comparison(self) -> None:
        self._assert_tokenizes_and_ignores_comment(
            r'if character == "\\", index + 1 < characters.count {' + "\n"
        )

    def test_swift_escaped_backslashes_in_replacements(self) -> None:
        self._assert_tokenizes_and_ignores_comment(
            r'let escaped = term.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%").replacingOccurrences(of: "_", with: "\\_")' + "\n"
        )

    def test_swift_escaped_backslash_in_relative_path_check(self) -> None:
        self._assert_tokenizes_and_ignores_comment(
            r'let matches = !relativePath.contains("\\")' + "\n"
        )

    def test_swift_escaped_backslash_in_token_dictionary(self) -> None:
        self._assert_tokenizes_and_ignores_comment(
            r'''let values = ["'": 39, "quote": 39, "k": 40, ";": 41, "semicolon": 41, "\\": 42, "backslash": 42,]''' + "\n"
        )

    def test_swift_escaped_backslash_in_path_condition(self) -> None:
        self._assert_tokenizes_and_ignores_comment(
            r'let matches = valid && !path.contains("\\")' + "\n"
        )

    def test_swift_escaped_backslash_before_multiline_closing_quotes(self) -> None:
        self._assert_tokenizes_and_ignores_comment('let text = """\nvalue\\\\\n"""\n')

    def test_swift_escaped_quote_after_escaped_backslash(self) -> None:
        self._assert_tokenizes_and_ignores_comment(r'let text = "\\\""' + "\n")

    def test_swift_scanner_error_names_the_file(self) -> None:
        import pathlib
        import subprocess
        import sys
        import tempfile

        script = pathlib.Path(__file__).with_name("logic_diff.py")
        with tempfile.TemporaryDirectory() as temp_dir:
            root = pathlib.Path(temp_dir)
            old_dir = root / "old"
            new_dir = root / "new"
            old_dir.mkdir()
            new_dir.mkdir()
            (old_dir / "sample.swift").write_text('let value = "unfinished\n')
            (new_dir / "sample.swift").write_text('let value = "complete"\n')
            result = subprocess.run(
                [sys.executable, "-I", str(script), "--old-dir", str(old_dir),
                 "--new-dir", str(new_dir)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
            self.assertIn("logic_diff.py: sample.swift: unterminated string literal",
                          result.stderr)


if __name__ == "__main__":
    unittest.main()
