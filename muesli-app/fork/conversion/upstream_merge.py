#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: UPSTREAM MERGE
# ───────────────────────────────────────────────────────────────

"""Merge an upstream release into a renamed fork tree.

Usage:
    python3 -I upstream_merge.py --upstream <git folder> --base <ref>
        --target <ref> --tree <folder> --renames <json> --report <file>
    python3 -I upstream_merge.py fidelity --expected <file> --actual <file>
        --report <file>

Output:
    Merge mode ends with a counter summary and writes detailed report records.
    Fidelity mode prints lost and left delta lines and a fidelity summary.

Exit status:
    0 when a merge has no conflicts or fidelity finds no lost lines, 1 when
    conflicts or lost lines were found, and 2 when an input cannot be used.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import re
import stat
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Any, Sequence

sys.dont_write_bytecode = True


LICENSE_PATTERN = re.compile(r"(?i)(^|[-_.])(licen[sc]e|notice|copying)([-_.]|$)")
LICENSE_EXEMPT_SUFFIXES = {".swift", ".m", ".h", ".c", ".py", ".sh"}


class MergeError(Exception):
    """An input or operation cannot be completed."""


@dataclass(frozen=True)
class Change:
    status: str
    old_path: str
    new_path: str


@dataclass(frozen=True)
class GitFile:
    mode: str | None
    kind: str | None
    content: bytes | None


@dataclass
class Work:
    status: str
    upstream_path: str
    source_path: str
    tree_path: str
    target_path: str
    issue: str = ""
    source_content: bytes | None = None
    base_content: bytes | None = None
    target_content: bytes | None = None
    base_mode: str | None = None
    target_mode: str | None = None
    tree_mode: int = 0
    old_upstream_path: str = ""


def _load_neighbor(name: str, file_name: str) -> Any:
    """Load a conversion helper from this file's directory."""
    helper_path = Path(__file__).with_name(file_name)
    spec = importlib.util.spec_from_file_location(name, helper_path)
    if spec is None or spec.loader is None:
        raise MergeError(f"cannot load {file_name}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


KEBAB_NAMES = _load_neighbor("_upstream_merge_kebab_names", "kebab_names.py")
LOGIC_DIFF = _load_neighbor("_upstream_merge_logic_diff", "logic_diff.py")


def _git(root: Path, arguments: Sequence[str]) -> bytes:
    """Run a read-only git command and return its standard output."""
    try:
        completed = subprocess.run(
            ["git", "-C", str(root), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            check=False,
        )
    except OSError as error:
        raise MergeError(f"cannot run git: {error}") from error
    if completed.returncode != 0:
        message = completed.stderr.decode("utf-8", "replace").strip()
        raise MergeError(message or "git command failed")
    return completed.stdout


def _resolve_ref(root: Path, ref: str) -> str:
    """Resolve a reference to a commit hash."""
    if not ref or ref.startswith("-"):
        raise MergeError(f"invalid ref: {ref}")
    output = _git(root, ["rev-parse", "--verify", "--end-of-options", ref + "^{commit}"])
    try:
        return output.decode("ascii").strip()
    except UnicodeDecodeError as error:
        raise MergeError(f"invalid ref: {ref}") from error


def _decode_path(value: bytes) -> str:
    """Decode one git path as UTF-8."""
    try:
        return value.decode("utf-8")
    except UnicodeDecodeError as error:
        raise MergeError("git path is not UTF-8") from error


def _read_changes(root: Path, base: str, target: str) -> list[Change]:
    """Read changed paths from git's NUL-delimited name-status output."""
    output = _git(root, ["diff", "--name-status", "-M", "-z", base, target])
    fields = output.split(b"\0")
    changes: list[Change] = []
    index = 0
    while index < len(fields) and fields[index]:
        status_value = fields[index].decode("ascii", "replace")
        index += 1
        if status_value.startswith("R"):
            if index + 1 >= len(fields):
                raise MergeError("incomplete rename in git diff")
            old_path = _decode_path(fields[index])
            new_path = _decode_path(fields[index + 1])
            index += 2
        else:
            if index >= len(fields):
                raise MergeError("incomplete path in git diff")
            old_path = _decode_path(fields[index])
            new_path = old_path
            index += 1
        changes.append(Change(status_value, old_path, new_path))
    return changes


def _git_file(root: Path, commit: str, path: str) -> GitFile:
    """Read a path's mode, object type, and bytes at a commit."""
    raw_path = os.fsencode(path)
    output = _git(
        root,
        ["--literal-pathspecs", "ls-tree", "-z", commit, "--", os.fsdecode(raw_path)],
    )
    entries = [entry for entry in output.split(b"\0") if entry]
    found: tuple[str, str] | None = None
    for entry in entries:
        header, separator, listed_path = entry.partition(b"\t")
        if not separator or listed_path != raw_path:
            continue
        bits = header.split()
        if len(bits) == 3:
            found = (bits[0].decode("ascii"), bits[1].decode("ascii"))
            break
    if found is None:
        return GitFile(None, None, None)
    mode, kind = found
    content: bytes | None = None
    if kind == "blob":
        content = _git(root, ["show", f"{commit}:{path}"])
    return GitFile(mode, kind, content)


def _valid_relative(path: str) -> bool:
    """Say whether a slash-separated path stays inside the tree."""
    pure = PurePosixPath(path)
    return bool(path) and not pure.is_absolute() and all(
        part not in {"", ".", ".."} for part in path.split("/")
    )


def _inspect_tree_path(root: Path, relative: str) -> str:
    """Return the safe filesystem kind of a path under the tree."""
    if not _valid_relative(relative):
        return "outside"
    current = root
    parts = relative.split("/")
    for index, part in enumerate(parts):
        current = current / part
        try:
            info = current.lstat()
        except FileNotFoundError:
            return "missing"
        except OSError as error:
            raise MergeError(f"cannot inspect tree path {relative}: {error}") from error
        if stat.S_ISLNK(info.st_mode):
            return "symlink"
        if index < len(parts) - 1 and not stat.S_ISDIR(info.st_mode):
            return "type"
        if index == len(parts) - 1:
            if stat.S_ISDIR(info.st_mode):
                return "dir"
            if stat.S_ISREG(info.st_mode):
                return "file"
            return "type"
    return "missing"


def _parent_problem(root: Path, relative: str) -> bool:
    """Say whether an existing parent component blocks a safe write."""
    parent = PurePosixPath(relative).parent.as_posix()
    if parent == ".":
        return False
    if not _valid_relative(parent):
        return True
    kind = _inspect_tree_path(root, parent)
    return kind not in {"dir", "missing"}


def _read_mapping(path: Path, root: Path) -> dict[str, str]:
    """Read and validate the upstream-to-tree rename map."""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise MergeError(f"cannot read rename map: {error}") from error
    if not isinstance(data, dict) or not all(
        isinstance(key, str) and isinstance(value, str)
        for key, value in data.items()
    ):
        raise MergeError("rename map must be a JSON object of strings")
    for tree_path in data.values():
        if _inspect_tree_path(root, tree_path) in {"missing", "outside"}:
            raise MergeError(f"rename map path does not exist: {tree_path}")
    return dict(data)


def _read_removed(root: Path) -> list[str]:
    """Read upstream paths excluded by the fork pin."""
    pin_path = root / "fork" / "UPSTREAM.json"
    if not pin_path.exists() and not pin_path.is_symlink():
        return []
    try:
        data = json.loads(pin_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        raise MergeError(f"cannot read UPSTREAM.json: {error}") from error
    if not isinstance(data, dict) or not isinstance(data.get("remove", []), list):
        raise MergeError("UPSTREAM.json remove must be a list")
    removed = data.get("remove", [])
    if not all(isinstance(item, str) for item in removed):
        raise MergeError("UPSTREAM.json remove must contain paths")
    return removed


def _is_skipped(path: str, removed: Sequence[str]) -> bool:
    """Say whether a path belongs to the fork or its removal list."""
    if path == "fork" or path.startswith("fork/"):
        return True
    return any(path == item.rstrip("/") or path.startswith(item.rstrip("/") + "/") for item in removed)


def _folder_map(root: Path, mapping: dict[str, str]) -> dict[str, str]:
    """Return map entries whose tree paths are existing directories."""
    return {
        upstream: tree
        for upstream, tree in mapping.items()
        if _inspect_tree_path(root, tree) == "dir"
    }


def _new_tree_path(
    upstream: str, folder_map: dict[str, str], original_folders: set[str]
) -> tuple[str, dict[str, str]]:
    """Compute an added path and the native folder entries it requires."""
    if upstream == "native" or upstream.startswith("native/"):
        parts = upstream.split("/")
        directory_parts = parts[:-1]
        ancestors = [
            old
            for old in folder_map
            if old == "native" or upstream.startswith(old + "/")
        ]
        old_parent = max(ancestors, key=len) if ancestors else "native"
        tree_parent = folder_map.get(old_parent, "native")
        old_prefix = old_parent.split("/")
        required: dict[str, str] = {}
        for name in directory_parts[len(old_prefix):]:
            old_prefix.append(name)
            old_folder = "/".join(old_prefix)
            mapped = folder_map.get(old_folder)
            if mapped is None:
                tree_name = (
                    KEBAB_NAMES.kebab_stem(name)
                    if any(char.isupper() for char in name) and "." not in name
                    else name
                )
                mapped = f"{tree_parent}/{tree_name}"
                folder_map[old_folder] = mapped
            if old_folder not in original_folders:
                required[old_folder] = mapped
            tree_parent = mapped
        file_name = parts[-1]
        if file_name.endswith(".swift"):
            file_name = KEBAB_NAMES.kebab_name(file_name)
        return f"{tree_parent}/{file_name}", required
    parent = PurePosixPath(upstream).parent.as_posix()
    file_name = PurePosixPath(upstream).name
    if file_name.endswith(".swift"):
        file_name = KEBAB_NAMES.kebab_name(file_name)
    tree_path = file_name if parent == "." else f"{parent}/{file_name}"
    return tree_path, {}


def _is_binary(content: bytes) -> bool:
    """Say whether bytes cannot be treated as UTF-8 text."""
    if b"\0" in content:
        return True
    try:
        content.decode("utf-8")
    except UnicodeDecodeError:
        return True
    return False


def _compile_folder_pattern(
    folder_pairs: dict[str, str]
) -> tuple[re.Pattern[str] | None, dict[str, str], list[str]]:
    """Compile path substitutions and return capitalized folder names."""
    names: dict[str, str] = {}
    pairs = sorted(folder_pairs.items())
    for old, new in pairs:
        for old_part, new_part in zip(old.split("/"), new.split("/")):
            names[old_part] = new_part
    forms: dict[str, str] = {}
    for old, new in pairs:
        parts = old.split("/")
        for start in range(len(parts) - 1):
            tail = parts[start:]
            forms["/".join(tail)] = "/".join(names.get(part, part) for part in tail)
    for old, new in pairs:
        parts = old.split("/")
        if len(parts) >= 2:
            forms["../" + parts[-1]] = "../" + new.split("/")[-1]
    pattern: re.Pattern[str] | None = None
    if forms:
        alternatives = "|".join(re.escape(form) for form in sorted(forms, key=len, reverse=True))
        pattern = re.compile(r"(?<![\w+-])(?:" + alternatives + r")(?![\w+-])(?!\.\w)")
    capitals = sorted(
        {part for old, _new in pairs for part in old.split("/") if any(char.isupper() for char in part)},
        key=len,
        reverse=True,
    )
    return pattern, forms, capitals


def _license_file(path: str) -> bool:
    """Say whether a file is a license or notice outside source suffixes."""
    name = PurePosixPath(path).name
    suffix = PurePosixPath(name).suffix.lower()
    return bool(LICENSE_PATTERN.search(name)) and suffix not in LICENSE_EXEMPT_SUFFIXES


def _rewrite_bytes(
    content: bytes,
    path: str,
    pattern: re.Pattern[str] | None,
    replacements: dict[str, str],
) -> bytes:
    """Apply path substitutions to eligible text bytes."""
    if pattern is None or _is_binary(content) or _license_file(path):
        return content
    text = content.decode("utf-8")
    return pattern.sub(lambda match: replacements[match.group(0)], text).encode("utf-8")


def _folder_name_remains(content: bytes, capitals: Sequence[str]) -> bool:
    """Say whether rewritten text still names a capitalized folder by a slash."""
    if not capitals or _is_binary(content):
        return False
    alternatives = "|".join(re.escape(name) for name in capitals)
    pattern = re.compile(r"(?<![\w+-])(?:" + alternatives + r")/|/(?:" + alternatives + r")(?![\w+-])")
    return bool(pattern.search(content.decode("utf-8")))


def _merge_file(root: Path, current: bytes, base: bytes, target: bytes) -> tuple[bytes, int]:
    """Merge text bytes with git's diff3 conflict markers."""
    with tempfile.TemporaryDirectory(prefix=".upstream-merge-", dir=root) as temporary:
        here = Path(temporary) / "here"
        base_path = Path(temporary) / "base"
        target_path = Path(temporary) / "target"
        here.write_bytes(current)
        base_path.write_bytes(base)
        target_path.write_bytes(target)
        try:
            completed = subprocess.run(
                ["git", "merge-file", "--diff3", "-L", "fork", "-L", "base", "-L", "upstream",
                 str(here), str(base_path), str(target_path)],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
        except OSError as error:
            raise MergeError(f"cannot run git merge-file: {error}") from error
        if completed.returncode < 0 or completed.returncode > 127:
            message = completed.stderr.decode("utf-8", "replace").strip()
            raise MergeError(message or "git merge-file failed")
        return here.read_bytes(), completed.returncode


def _is_executable(mode: str | None) -> bool:
    """Say whether a git mode has an executable bit."""
    return mode is not None and bool(int(mode, 8) & 0o111)


def _is_regular_git_file(file: GitFile) -> bool:
    """Say whether a git entry is a regular non-executable or executable file."""
    return file.kind == "blob" and file.mode in {"100644", "100755"}


def _target_file(root: Path, commit: str, path: str, cache: dict[tuple[str, str], GitFile]) -> GitFile:
    """Read one git file once per commit and path."""
    key = (commit, path)
    if key not in cache:
        cache[key] = _git_file(root, commit, path)
    return cache[key]


def _source_tree_path(path: str, mapping: dict[str, str]) -> str:
    """Translate an upstream path through the current rename map."""
    return mapping.get(path, path)


def _same_tree_file(root: Path, first: str, second: str) -> bool:
    """Say whether two path spellings reach the same existing file."""
    if first == second:
        return True
    try:
        return os.path.samefile(root / first, root / second)
    except OSError:
        return False


def _plan_work(
    root: Path,
    upstream: Path,
    changes: Sequence[Change],
    mapping: dict[str, str],
    removed: Sequence[str],
    base_commit: str,
    target_commit: str,
    cache: dict[tuple[str, str], GitFile],
) -> tuple[list[Work], dict[str, str]]:
    """Classify changed paths and compute candidate tree destinations."""
    original_folders = _folder_map(root, mapping)
    folder_map = dict(original_folders)
    works: list[Work] = []
    accepted_folders: dict[str, str] = {}
    reserved_paths: set[str] = set()
    for change in changes:
        status = change.status[:1]
        old_path, new_path = change.old_path, change.new_path
        old_skipped = _is_skipped(old_path, removed)
        new_skipped = _is_skipped(new_path, removed)
        if status != "R" and (old_skipped if status == "D" else new_skipped):
            works.append(Work("S", old_path if status == "D" else new_path, "", "", ""))
            continue
        if status == "R":
            if old_skipped and new_skipped:
                works.append(Work("S", new_path, old_path, "", ""))
                continue
            if old_skipped:
                status = "A"
            elif new_skipped:
                status = "D"
            else:
                candidate, needed = _new_tree_path(new_path, folder_map, set(original_folders))
                source_tree = _source_tree_path(old_path, mapping)
                source_kind = _inspect_tree_path(root, source_tree)
                destination_kind = _inspect_tree_path(root, candidate)
                issue = ""
                if source_kind == "missing":
                    issue = "missing"
                elif source_kind != "file" or _parent_problem(root, candidate):
                    issue = "type"
                elif destination_kind == "symlink" or destination_kind in {"outside", "type"}:
                    issue = "type"
                elif destination_kind != "missing" and not _same_tree_file(root, source_tree, candidate):
                    issue = "exists"
                old_file = _target_file(upstream, base_commit, old_path, cache)
                new_file = _target_file(upstream, target_commit, new_path, cache)
                if issue == "" and (not _is_regular_git_file(old_file) or not _is_regular_git_file(new_file)):
                    issue = "type"
                tree_content: bytes | None = None
                tree_mode = 0
                if issue == "":
                    try:
                        tree_content = (root / source_tree).read_bytes()
                        tree_mode = stat.S_IMODE((root / source_tree).stat().st_mode)
                    except OSError as error:
                        raise MergeError(f"cannot read tree file {source_tree}: {error}") from error
                    if _is_binary(old_file.content or b"") or _is_binary(new_file.content or b""):
                        if tree_content != old_file.content:
                            issue = "binary"
                    if issue == "" and candidate.casefold() in reserved_paths:
                        issue = "exists"
                    if issue == "":
                        reserved_paths.add(candidate.casefold())
                        accepted_folders.update(needed)
                works.append(Work(
                    "R", new_path, source_tree, candidate, candidate, issue,
                    tree_content, old_file.content, new_file.content, old_file.mode,
                    new_file.mode, tree_mode, old_upstream_path=old_path))
                continue
        if status == "A":
            target_file = _target_file(upstream, target_commit, new_path, cache)
            candidate, needed = _new_tree_path(new_path, folder_map, set(original_folders))
            kind = _inspect_tree_path(root, candidate)
            issue = ""
            if not _is_regular_git_file(target_file):
                issue = "type"
            elif kind == "symlink" or kind in {"outside", "type"} or _parent_problem(root, candidate):
                issue = "type"
            elif kind != "missing":
                issue = "exists"
            if not issue and candidate.casefold() in reserved_paths:
                issue = "exists"
            if not issue:
                reserved_paths.add(candidate.casefold())
                accepted_folders.update(needed)
            works.append(Work("A", new_path, "", candidate, candidate, issue,
                              target_content=target_file.content, target_mode=target_file.mode))
            continue
        if status == "D":
            old_file = _target_file(upstream, base_commit, old_path, cache)
            tree_path = _source_tree_path(old_path, mapping)
            kind = _inspect_tree_path(root, tree_path)
            issue = "" if kind in {"file", "missing"} else "type"
            if not _is_regular_git_file(old_file):
                issue = "type"
            content: bytes | None = None
            if kind == "file":
                try:
                    content = (root / tree_path).read_bytes()
                except OSError as error:
                    raise MergeError(f"cannot read tree file {tree_path}: {error}") from error
            works.append(Work("D", old_path, tree_path, tree_path, "", issue,
                              source_content=content, base_content=old_file.content,
                              base_mode=old_file.mode))
            continue
        if status == "M":
            old_file = _target_file(upstream, base_commit, old_path, cache)
            new_file = _target_file(upstream, target_commit, new_path, cache)
            tree_path = _source_tree_path(new_path, mapping)
            kind = _inspect_tree_path(root, tree_path)
            issue = "missing" if kind == "missing" else ""
            if kind not in {"file", "missing"}:
                issue = "type"
            if not _is_regular_git_file(old_file) or not _is_regular_git_file(new_file):
                issue = "type"
            content: bytes | None = None
            tree_mode = 0
            if kind == "file":
                try:
                    content = (root / tree_path).read_bytes()
                    tree_mode = stat.S_IMODE((root / tree_path).stat().st_mode)
                except OSError as error:
                    raise MergeError(f"cannot read tree file {tree_path}: {error}") from error
            works.append(Work("M", new_path, tree_path, tree_path, tree_path, issue,
                              content, old_file.content, new_file.content,
                              old_file.mode, new_file.mode, tree_mode))
            continue
        if status == "T" or status not in {"R", "A", "D", "M"}:
            path = new_path
            works.append(Work("T", path, "", _source_tree_path(path, mapping), "", "type"))
    return works, accepted_folders


def _write_mode(work: Work) -> int:
    """Choose permissions for an accepted upstream file."""
    base_exec = _is_executable(work.base_mode)
    target_exec = _is_executable(work.target_mode)
    if work.status == "A":
        return 0o755 if target_exec else 0o644
    if base_exec == target_exec:
        return work.tree_mode or 0o644
    return (work.tree_mode & 0o666) | (0o111 if target_exec else 0)


def _add_conflict(records: list[str], work: Work, kind: str, hunks: int = 0) -> None:
    """Append one conflict record for a work item."""
    records.append(f"conflict\t{kind}\t{work.upstream_path}\t{work.tree_path}\t{hunks}")


def _run_merge(args: argparse.Namespace) -> int:
    """Validate inputs, plan the update, then write the resulting tree."""
    upstream = Path(args.upstream)
    tree = Path(args.tree)
    if not upstream.is_dir() or not tree.is_dir() or tree.is_symlink():
        raise MergeError("--upstream and --tree must be folders")
    try:
        mapping = _read_mapping(Path(args.renames), tree)
        removed = _read_removed(tree)
    except OSError as error:
        raise MergeError(str(error)) from error
    report_path = Path(args.report)
    rename_path = Path(args.renames)
    if report_path.is_symlink() or rename_path.is_symlink():
        raise MergeError("--renames and --report cannot be symbolic links")
    if report_path.is_dir():
        raise MergeError("--report must be a file path")
    if report_path.resolve() == rename_path.resolve():
        raise MergeError("--report and --renames must be different files")
    if not report_path.parent.is_dir():
        raise MergeError("report parent folder does not exist")
    base_commit = _resolve_ref(upstream, args.base)
    target_commit = _resolve_ref(upstream, args.target)
    if base_commit == target_commit:
        try:
            report_path.write_text("", encoding="utf-8")
        except OSError as error:
            raise MergeError(f"cannot write report: {error}") from error
        print("merged=0 conflicts=0 added=0 deleted=0 renamed=0 skipped=0")
        return 0
    changes = _read_changes(upstream, base_commit, target_commit)
    cache: dict[tuple[str, str], GitFile] = {}
    works, added_folders = _plan_work(
        tree, upstream, changes, mapping, removed, base_commit, target_commit, cache
    )
    final_folders = _folder_map(tree, mapping)
    final_folders.update(added_folders)
    pattern, replacements, capitals = _compile_folder_pattern(final_folders)
    new_mapping = dict(mapping)
    write_items: list[tuple[str, bytes, int]] = []
    delete_paths: list[str] = []
    report: list[str] = []
    counts = {key: 0 for key in ("merged", "conflicts", "added", "deleted", "renamed", "skipped")}
    for work in works:
        if work.status == "S":
            counts["skipped"] += 1
            continue
        if work.issue:
            _add_conflict(report, work, work.issue)
            if work.status == "R":
                report.append(f"renamed\t{work.old_upstream_path}\t{work.upstream_path}")
            counts["conflicts"] += 1
            continue
        if work.status == "T":
            _add_conflict(report, work, "type")
            counts["conflicts"] += 1
            continue
        if work.status == "D":
            if work.source_content is not None:
                base_bytes = work.base_content or b""
                base_binary = _is_binary(base_bytes)
                if not base_binary:
                    base_bytes = _rewrite_bytes(base_bytes, work.upstream_path, pattern, replacements)
                try:
                    differs = LOGIC_DIFF.compare_source(
                        base_bytes, work.source_content, work.upstream_path, mapping
                    )
                except LOGIC_DIFF.DiffError:
                    differs = True
                if differs:
                    _add_conflict(report, work, "changed-here")
                    counts["conflicts"] += 1
                    continue
                delete_paths.append(work.tree_path)
            new_mapping.pop(work.upstream_path, None)
            counts["deleted"] += 1
            continue
        if work.status == "A":
            content = work.target_content or b""
            if not _is_binary(content):
                content = _rewrite_bytes(content, work.upstream_path, pattern, replacements)
                if not _license_file(work.upstream_path):
                    report.append(f"rewrite\t{work.tree_path}")
                    if _folder_name_remains(content, capitals):
                        report.append(f"folder-name\t{work.tree_path}")
            write_items.append((work.tree_path, content, _write_mode(work)))
            report.append(f"added\t{work.tree_path}")
            counts["added"] += 1
            if work.tree_path != work.upstream_path or work.upstream_path.startswith("native/"):
                new_mapping[work.upstream_path] = work.tree_path
            continue
        base_bytes = work.base_content or b""
        target_bytes = work.target_content or b""
        if _is_binary(base_bytes) or _is_binary(target_bytes):
            if work.source_content != base_bytes:
                _add_conflict(report, work, "binary")
                counts["conflicts"] += 1
                continue
            result = target_bytes
            hunks = 0
        else:
            base_path = work.old_upstream_path if work.status == "R" else work.upstream_path
            base_bytes = _rewrite_bytes(base_bytes, base_path, pattern, replacements)
            target_bytes = _rewrite_bytes(target_bytes, work.upstream_path, pattern, replacements)
            result, hunks = _merge_file(tree, work.source_content or b"", base_bytes, target_bytes)
        if hunks:
            _add_conflict(report, work, "merge", hunks)
            counts["conflicts"] += 1
        elif work.status == "M":
            counts["merged"] += 1
        if (
            not _is_binary(work.base_content or b"")
            and not _is_binary(work.target_content or b"")
            and not _license_file(work.upstream_path)
        ):
            report.append(f"rewrite\t{work.target_path}")
            if _folder_name_remains(result, capitals):
                report.append(f"folder-name\t{work.target_path}")
        if work.status == "R":
            # A disk that ignores case keeps the old spelling unless the old file goes first.
            if work.source_path != work.target_path:
                delete_paths.append(work.source_path)
            new_mapping.pop(work.old_upstream_path, None)
            if work.target_path != work.upstream_path or work.upstream_path.startswith("native/"):
                new_mapping[work.upstream_path] = work.target_path
            report.append(f"renamed\t{work.old_upstream_path}\t{work.upstream_path}")
            if hunks == 0:
                if work.source_path != work.target_path:
                    report.append(f"added\t{work.target_path}")
                counts["renamed"] += 1
        write_items.append((work.target_path, result, _write_mode(work)))
    for old_folder, tree_folder in added_folders.items():
        new_mapping[old_folder] = tree_folder
    original_folder_paths = set(_folder_map(tree, mapping)) | set(added_folders)
    for path in delete_paths:
        try:
            (tree / path).unlink(missing_ok=True)
        except OSError as error:
            raise MergeError(f"cannot delete tree file {path}: {error}") from error
    # Emptied folders go before the writes, so a folder renamed only in case is made anew.
    for deleted in delete_paths:
        parent = (tree / deleted).parent
        while parent != tree:
            try:
                parent.rmdir()
            except OSError:
                break
            parent = parent.parent
    for path, content, mode in write_items:
        destination = tree / path
        temporary = ""
        try:
            destination.parent.mkdir(parents=True, exist_ok=True)
            descriptor, temporary = tempfile.mkstemp(prefix=".upstream-merge-", dir=destination.parent)
            with os.fdopen(descriptor, "wb") as handle:
                handle.write(content)
            os.chmod(temporary, mode)
            os.replace(temporary, destination)
        except OSError as error:
            if temporary:
                Path(temporary).unlink(missing_ok=True)
            raise MergeError(f"cannot write tree file {path}: {error}") from error
    for upstream_path in original_folder_paths:
        tree_path = new_mapping.get(upstream_path)
        if tree_path is not None and _inspect_tree_path(tree, tree_path) == "missing":
            new_mapping.pop(upstream_path, None)
    try:
        Path(args.renames).write_text(
            json.dumps(new_mapping, indent=2, ensure_ascii=False, sort_keys=True) + "\n",
            encoding="utf-8",
        )
        report_path.write_text("".join(line + "\n" for line in report), encoding="utf-8")
    except OSError as error:
        raise MergeError(f"cannot write output: {error}") from error
    print(
        " ".join(f"{key}={counts[key]}" for key in
                 ("merged", "conflicts", "added", "deleted", "renamed", "skipped"))
    )
    return 1 if counts["conflicts"] else 0


def _read_lines(path: Path) -> list[str]:
    """Read UTF-8 lines without their newline terminators."""
    return path.read_text(encoding="utf-8").splitlines()


def _translate_line(line: str, renames: dict[str, str]) -> str:
    """Translate an expected upstream path through reported renames."""
    if line.startswith("only-new "):
        return line
    prefix = "only-old " if line.startswith("only-old ") else ""
    path = line[len(prefix):]
    return prefix + renames.get(path, path)


def _run_fidelity(args: argparse.Namespace) -> int:
    """Compare actual delta lines with expected and reported conflicts."""
    try:
        expected = _read_lines(Path(args.expected))
        actual = _read_lines(Path(args.actual))
        records = _read_lines(Path(args.report))
    except (OSError, UnicodeError) as error:
        print(f"error: cannot read fidelity input: {error}", file=sys.stderr)
        return 2
    renames: dict[str, str] = {}
    conflicts: set[str] = set()
    for line in records:
        fields = line.split("\t")
        if fields[0] == "renamed" and len(fields) >= 3:
            renames[fields[1]] = fields[2]
        elif fields[0] == "conflict" and len(fields) >= 4:
            conflicts.update({fields[2], "only-old " + fields[2], "only-new " + fields[3]})
    translated = [_translate_line(line, renames) for line in expected]
    allowed = set(translated) | conflicts
    lost = [line for line in actual if line not in allowed]
    left = [line for line in translated if line not in actual]
    for line in lost:
        print(f"lost {line}")
    for line in left:
        print(f"left {line}")
    if lost:
        print(f"fidelity=failed lost={len(lost)}")
        return 1
    print(f"fidelity=ok left={len(left)}")
    return 0


def _parser() -> argparse.ArgumentParser:
    """Build the merge command parser."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--upstream", required=True)
    parser.add_argument("--base", required=True)
    parser.add_argument("--target", required=True)
    parser.add_argument("--tree", required=True)
    parser.add_argument("--renames", required=True)
    parser.add_argument("--report", required=True)
    return parser


def _fidelity_parser() -> argparse.ArgumentParser:
    """Build the fidelity command parser."""
    parser = argparse.ArgumentParser(description="Check whether an upstream delta was lost.")
    parser.add_argument("--expected", required=True)
    parser.add_argument("--actual", required=True)
    parser.add_argument("--report", required=True)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    """Run merge or fidelity mode."""
    values = list(sys.argv[1:] if argv is None else argv)
    if values and values[0] == "fidelity":
        args = _fidelity_parser().parse_args(values[1:])
        return _run_fidelity(args)
    args = _parser().parse_args(values)
    try:
        return _run_merge(args)
    except (MergeError, OSError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    except Exception as error:
        print(f"error: unexpected failure: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
