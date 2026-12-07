#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: KEBAB FILE NAMES
# ───────────────────────────────────────────────────────────────

"""Convert Swift file names to kebab case and audit a rename of them.

One spelling pass feeds the map, the audit, the reference scan and the
rewrite, so every subcommand agrees on the same split.

Usage:
    python3 -I kebab_names.py name <stem>
    python3 -I kebab_names.py map <root>
    python3 -I kebab_names.py check <map> <root>
    python3 -I kebab_names.py refs <map> <root>
    python3 -I kebab_names.py dangling <root>
    python3 -I kebab_names.py rewrite <map> <file list>
    python3 -I kebab_names.py apply <map> <root>

Output:
    map prints a JSON object from old path to new path.
    check prints any collision, an untracked file at a new name included,
    and ends with `renames=<n> collisions=<n> case-only=<n>`.
    refs prints `<path>:<line>` for every line that names an old file.
    dangling prints each missing file name and ends with `dangling=<n>`.
    rewrite and apply print what they changed.

A base name here is the final path component, extension included:
`Sources/App/AppState.swift` has the base name `AppState.swift`.

Exit status:
    0 when the command succeeded, 1 when check counted a collision or
    dangling found a missing name, 2 when an input could not be used.
"""

from __future__ import annotations

import argparse
import json
import os
import posixpath
import re
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

# These eight brand words would otherwise split at their own capitals.
# The list is exact and matches by case, before any other split.
BRAND_WORDS: Tuple[str, ...] = (
    "ICloud",
    "ChatGPT",
    "CoreML",
    "OpenAI",
    "LiteRT",
    "RoPE",
    "IPhone",
    "QoL",
)

KEPT_FILE_NAMES = frozenset({"main.swift", "Package.swift"})
SWIFT_SUFFIX = ".swift"

_WORD_SEPARATOR = re.compile(r"[^0-9A-Za-z]+")
_SWIFT_MENTION = re.compile(
    r"(?<![0-9A-Za-z_+@./-])"
    r"((?:[0-9A-Za-z_+@.-]+/)*[0-9A-Za-z_+@.-]+\.swift)"
    r"(?![0-9A-Za-z_+@./-])"
)
_BUILD_SUFFIXES = frozenset(
    {
        ".bash",
        ".cfg",
        ".mk",
        ".pbxproj",
        ".plist",
        ".py",
        ".sh",
        ".toml",
        ".xcconfig",
        ".yaml",
        ".yml",
        ".zsh",
    }
)
_BUILD_NAMES = frozenset({"Dockerfile", "Makefile", "makefile"})


def _brand_fits(text: str, index: int, brand: str) -> bool:
    """Say whether a brand occurrence sits on a whole-word border."""
    before = text[index - 1] if index else ""
    after_index = index + len(brand)
    after = text[after_index] if after_index < len(text) else ""
    before_ok = (
        not before or before.islower() or before.isdigit() or before == "_"
    )
    after_ok = (
        not after
        or after.isupper()
        or after.isdigit()
        or after == "_"
        or after == "-"
    )
    return before_ok and after_ok


def _brand_chunks(text: str) -> List[Tuple[str, str]]:
    """Yield the text and brand chunks of one plus-free part, in order.

    The earliest whole-word brand wins; length breaks a tie at the same
    index.
    """
    chunks: List[Tuple[str, str]] = []
    remaining = text
    while remaining:
        best_index = -1
        best_brand = ""
        for brand in BRAND_WORDS:
            start = 0
            while True:
                index = remaining.find(brand, start)
                if index == -1:
                    break
                if _brand_fits(remaining, index, brand):
                    same_index = index == best_index
                    if best_index == -1 or index < best_index or (
                        same_index and len(brand) > len(best_brand)
                    ):
                        best_index = index
                        best_brand = brand
                    break
                start = index + 1
        if best_index == -1:
            chunks.append(("text", remaining))
            break
        if best_index:
            chunks.append(("text", remaining[:best_index]))
        chunks.append(("brand", best_brand.lower()))
        remaining = remaining[best_index + len(best_brand) :]
    return chunks


def _split_plain(segment: str) -> List[str]:
    """Split one alphanumeric segment at the word borders of rules 4 to 6."""
    words: List[str] = []
    current: List[str] = []
    for index, char in enumerate(segment):
        if char.isupper():
            previous = segment[index - 1] if index else ""
            following = segment[index + 1] if index + 1 < len(segment) else ""
            starts_word = bool(current) and (
                previous.islower()
                or previous.isdigit()
                or (previous.isupper() and following.islower())
            )
            if starts_word:
                words.append("".join(current))
                current = []
        current.append(char.lower())
    if current:
        words.append("".join(current))
    return words


def _kebab_part(part: str) -> str:
    """Convert one plus-free part, keeping a brand word as one word."""
    pieces: List[str] = []
    chunks = _brand_chunks(part)
    for index, (kind, chunk) in enumerate(chunks):
        if kind == "brand":
            pieces.append(chunk)
            continue
        if index and chunks[index - 1][0] == "brand":
            attached = re.match(r"[0-9a-z]+", chunk)
            if attached:
                pieces[-1] += attached.group(0)
                chunk = chunk[attached.end() :]
        for segment in _WORD_SEPARATOR.split(chunk):
            if segment:
                pieces.extend(_split_plain(segment))
    return "-".join(piece for piece in pieces if piece)


def kebab_stem(stem: str) -> str:
    """Convert a Swift stem without its extension to kebab case.

    Args:
        stem: The file name without `.swift`, for example
            `MuesliController+DictationFormatting`.

    Returns:
        The kebab-case stem, with `+` kept between converted parts.
    """
    return "+".join(_kebab_part(part) for part in stem.split("+"))


def kebab_name(file_name: str) -> str:
    """Convert a Swift file name, or a bare stem, to kebab case.

    Args:
        file_name: A name such as `AppState.swift` or `AppState`.

    Returns:
        The converted name, with `.swift` kept when it was given.
    """
    if file_name in KEPT_FILE_NAMES:
        return file_name
    if file_name.endswith(SWIFT_SUFFIX):
        stem = file_name[: -len(SWIFT_SUFFIX)]
        suffix = SWIFT_SUFFIX
    else:
        stem = file_name
        suffix = ""
    return kebab_stem(stem) + suffix


def _run_git(root: Path, arguments: Sequence[str]) -> subprocess.CompletedProcess:
    """Run one git command inside a repository and capture its output."""
    return subprocess.run(
        ["git", "-C", str(root), *arguments],
        capture_output=True,
        text=True,
        check=False,
    )


def _tracked_files(root: Path) -> List[str]:
    """List the repository paths that git tracks, sorted by git."""
    completed = _run_git(root, ["ls-files", "-z"])
    if completed.returncode != 0:
        message = completed.stderr.strip() or "git ls-files failed"
        raise RuntimeError(message)
    return [entry for entry in completed.stdout.split("\0") if entry]


def build_map(root: Path) -> Dict[str, str]:
    """Build the old-path to new-path map for the tracked Swift files.

    `main.swift` and `Package.swift` are absent because the compiler and
    SwiftPM require those names.

    Args:
        root: The git folder to inspect.

    Returns:
        A mapping sorted by old path.
    """
    mapping: Dict[str, str] = {}
    for path in _tracked_files(root):
        name = posixpath.basename(path)
        if not name.endswith(SWIFT_SUFFIX) or name in KEPT_FILE_NAMES:
            continue
        new_name = kebab_name(name)
        parent = posixpath.dirname(path)
        mapping[path] = posixpath.join(parent, new_name) if parent else new_name
    return dict(sorted(mapping.items()))


def _load_map(path: Path) -> Dict[str, str]:
    """Read a rename map and check that it is a JSON object of strings."""
    with path.open("r", encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict) or not all(
        isinstance(key, str) and isinstance(value, str)
        for key, value in data.items()
    ):
        raise ValueError(f"{path} is not a JSON object of strings")
    return data


def _read_text(path: Path) -> Optional[str]:
    """Read a text file, returning None for a binary or unreadable file."""
    try:
        data = path.read_bytes()
    except OSError:
        return None
    if b"\0" in data:
        return None
    return data.decode("utf-8", "replace")


def _base_name_pattern(names: Sequence[str]) -> "re.Pattern[str]":
    """Compile a whole-name pattern for a set of file base names."""
    alternatives = "|".join(
        re.escape(name) for name in sorted(names, key=len, reverse=True)
    )
    return re.compile(
        r"(?<![0-9A-Za-z_.])(?:" + alternatives + r")(?![0-9A-Za-z_.])"
    )


def _swift_string_fragments(text: str) -> List[str]:
    """Return the contents of the Swift string literals in one source file.

    Line and block comments are skipped, so a file name quoted inside a
    comment is not read as a string.
    """
    fragments: List[str] = []
    current: List[str] = []
    inside = False
    escaped = False
    line_comment = False
    block_depth = 0
    index = 0
    while index < len(text):
        char = text[index]
        following = text[index + 1] if index + 1 < len(text) else ""
        if line_comment:
            if char == "\n":
                line_comment = False
            index += 1
            continue
        if block_depth:
            if char == "/" and following == "*":
                block_depth += 1
                index += 2
            elif char == "*" and following == "/":
                block_depth -= 1
                index += 2
            else:
                index += 1
            continue
        if inside:
            if escaped:
                current.append(char)
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                fragments.append("".join(current))
                current = []
                inside = False
            else:
                current.append(char)
            index += 1
            continue
        if char == "/" and following == "/":
            line_comment = True
            index += 2
            continue
        if char == "/" and following == "*":
            block_depth = 1
            index += 2
            continue
        if char == '"':
            inside = True
        index += 1
    return fragments


def _swiftpm_target(path: str) -> Optional[str]:
    """Return the SwiftPM target folder of a path, or None outside a sources or tests folder."""
    parts = path.split("/")
    directories = parts[:-1]
    for index, part in enumerate(directories):
        if part.lower() not in ("sources", "tests"):
            continue
        end = index + 2 if index + 1 < len(directories) else index + 1
        return "/".join(directories[:end])
    return None


def _final_swift_paths(
    mapping: Dict[str, str], tracked: Sequence[str]
) -> List[Tuple[str, str]]:
    """Pair every tracked Swift path with the path it holds after the rename."""
    finals: List[Tuple[str, str]] = []
    tracked_set = set(tracked)
    for path in tracked:
        if path.endswith(SWIFT_SUFFIX):
            finals.append((path, mapping.get(path, path)))
    for old, new in mapping.items():
        if old not in tracked_set and old.endswith(SWIFT_SUFFIX):
            finals.append((old, new))
    return finals


def _folder_collisions(
    finals: Sequence[Tuple[str, str]]
) -> Tuple[int, List[str]]:
    """Count extra files that share a folder and a name when case is ignored."""
    groups: Dict[Tuple[str, str], List[str]] = {}
    for _old, new in finals:
        key = (posixpath.dirname(new).lower(), posixpath.basename(new).lower())
        groups.setdefault(key, []).append(new)
    count = 0
    lines: List[str] = []
    for group in groups.values():
        if len(group) < 2:
            continue
        count += len(group) - 1
        lines.append("collision folder " + " ".join(sorted(group)))
    return count, lines


def _target_collisions(
    finals: Sequence[Tuple[str, str]]
) -> Tuple[int, List[str]]:
    """Count extra files with one base name inside one SwiftPM target."""
    groups: Dict[Tuple[str, str], List[str]] = {}
    for _old, new in finals:
        target = _swiftpm_target(new)
        if target is None:
            continue
        key = (target, posixpath.basename(new).lower())
        groups.setdefault(key, []).append(new)
    count = 0
    lines: List[str] = []
    for group in groups.values():
        if len(group) < 2:
            continue
        folders = {posixpath.dirname(path).lower() for path in group}
        extra = len(folders) - 1
        if extra > 0:
            count += extra
            lines.append("collision target " + " ".join(sorted(group)))
    return count, lines


def _occupied_collisions(
    mapping: Dict[str, str], tracked: Sequence[str]
) -> Tuple[int, List[str]]:
    """Count new names that another tracked file still holds."""
    finals = {path: mapping.get(path, path) for path in tracked}
    holders = {path.lower(): path for path in tracked}
    count = 0
    lines: List[str] = []
    for old, new in sorted(mapping.items()):
        if old == new:
            continue
        holder = holders.get(new.lower())
        if holder is None or holder == old:
            continue
        if finals.get(holder, holder).lower() == new.lower():
            continue
        count += 1
        lines.append(f"collision occupied {old} -> {new} held by {holder}")
    return count, lines


def _untracked_collisions(
    mapping: Dict[str, str], tracked: Sequence[str], root: Path
) -> Tuple[int, List[str]]:
    """Count new names that an untracked file on disk already holds."""
    tracked_set = set(tracked)
    holders = {path.lower(): path for path in tracked}
    count = 0
    lines: List[str] = []
    for old, new in sorted(mapping.items()):
        if old == new or new in tracked_set:
            continue
        target = root / new
        if not (target.exists() or target.is_symlink()):
            continue
        # On a disk that ignores case the target can be a tracked file under
        # another spelling: the source itself in a case-only rename, or a
        # holder the occupied audit already judges.
        holder = holders.get(new.lower())
        try:
            if target.samefile(root / old) or (
                holder is not None and target.samefile(root / holder)
            ):
                continue
        except OSError:
            pass
        count += 1
        lines.append(f"collision untracked {old} -> {new}")
    return count, lines


def _temporary_name(new: str, root: Path) -> str:
    """Pick a free temporary name beside a case-only rename target."""
    candidate = f"{new}.kebab-tmp"
    counter = 1
    while (root / candidate).exists():
        candidate = f"{new}.kebab-tmp{counter}"
        counter += 1
    return candidate


def _git_failure(
    completed: subprocess.CompletedProcess, source: str, destination: str
) -> int:
    """Report a failed git move and return the tool's failure status."""
    message = completed.stderr.strip() or completed.stdout.strip() or "git mv failed"
    print(f"error: git mv {source} -> {destination}: {message}", file=sys.stderr)
    return 2


def _is_build_or_script(path: str, text: str) -> bool:
    """Say whether a tracked file is a build file or a script."""
    name = posixpath.basename(path)
    suffix = posixpath.splitext(name)[1].lower()
    if suffix in _BUILD_SUFFIXES or name in _BUILD_NAMES:
        return True
    if not suffix and text.startswith("#!"):
        first_line = text.splitlines()[0]
        return "sh" in first_line or "python" in first_line
    return False


def _is_test_source(path: str) -> bool:
    """Say whether a Swift path belongs to a test source."""
    parts = path.split("/")
    if any(part.lower() in ("tests", "test") for part in parts[:-1]):
        return True
    name = parts[-1]
    stem = name[: -len(SWIFT_SUFFIX)] if name.endswith(SWIFT_SUFFIX) else name
    return stem.endswith("Tests") or stem.endswith("Test")


def _swift_files_on_disk(root: Path) -> set:
    """Collect the repo-relative Swift paths that exist in the working tree."""
    paths = set()
    for directory, subdirectories, file_names in os.walk(root):
        subdirectories[:] = [
            name
            for name in subdirectories
            if name not in {".build", ".git", ".swiftpm"}
        ]
        for name in file_names:
            if name.endswith(SWIFT_SUFFIX):
                relative = (Path(directory) / name).relative_to(root)
                paths.add(relative.as_posix())
    return paths


def _mention_exists(mention: str, paths: set, basenames: set) -> bool:
    """Say whether a file name mentioned by a build file or a test exists."""
    normalized = posixpath.normpath(mention)
    if normalized in paths:
        return True
    if "/" in normalized:
        return any(path.endswith("/" + normalized) for path in paths)
    return normalized in basenames


def _command_name(args: argparse.Namespace) -> int:
    """Print the kebab-case form of one stem."""
    print(kebab_name(args.stem))
    return 0


def _command_map(args: argparse.Namespace) -> int:
    """Print the rename map of the tracked Swift files as JSON."""
    print(json.dumps(build_map(Path(args.root)), indent=2))
    return 0


def _command_check(args: argparse.Namespace) -> int:
    """Audit a rename map for duplicate names and occupied targets."""
    mapping = _load_map(Path(args.path_map))
    root = Path(args.root)
    tracked = _tracked_files(root)
    finals = _final_swift_paths(mapping, tracked)
    folder_count, folder_lines = _folder_collisions(finals)
    target_count, target_lines = _target_collisions(finals)
    occupied_count, occupied_lines = _occupied_collisions(mapping, tracked)
    untracked_count, untracked_lines = _untracked_collisions(mapping, tracked, root)
    for line in sorted(
        folder_lines + target_lines + occupied_lines + untracked_lines
    ):
        print(line)
    renames = sum(1 for old, new in mapping.items() if old != new)
    case_only = sum(
        1
        for old, new in mapping.items()
        if old != new and old.lower() == new.lower()
    )
    collisions = folder_count + target_count + occupied_count + untracked_count
    print(
        f"renames={renames} collisions={collisions} case-only={case_only}"
    )
    return 1 if collisions else 0


def _renamed_swift_names(mapping: Dict[str, str]) -> Dict[str, str]:
    """Map the old base name of every Swift file whose name changes to its new one.

    A rename map also holds folders and files that moved with their folder and
    kept their name. Neither is a file name to look for or to replace.
    """
    return {
        posixpath.basename(old): posixpath.basename(new)
        for old, new in mapping.items()
        if old.endswith(SWIFT_SUFFIX)
        and posixpath.basename(old) != posixpath.basename(new)
    }


def _command_refs(args: argparse.Namespace) -> int:
    """Print every tracked line that names an old file."""
    mapping = _load_map(Path(args.path_map))
    names = sorted(_renamed_swift_names(mapping))
    if not names:
        return 0
    pattern = _base_name_pattern(names)
    root = Path(args.root)
    for path in _tracked_files(root):
        text = _read_text(root / path)
        if text is None:
            continue
        for line_number, line in enumerate(text.splitlines(), 1):
            if pattern.search(line):
                print(f"{path}:{line_number}")
    return 0


def _command_dangling(args: argparse.Namespace) -> int:
    """Print Swift names mentioned by build files, scripts or test strings."""
    root = Path(args.root)
    tracked = _tracked_files(root)
    paths = set(tracked) | _swift_files_on_disk(root)
    basenames = {
        posixpath.basename(path)
        for path in paths
        if path.endswith(SWIFT_SUFFIX)
    }
    missing = set()
    for path in tracked:
        text = _read_text(root / path)
        if text is None:
            continue
        if path.endswith(SWIFT_SUFFIX):
            if not _is_test_source(path):
                continue
            mentions: List[str] = []
            for fragment in _swift_string_fragments(text):
                mentions.extend(_SWIFT_MENTION.findall(fragment))
        elif _is_build_or_script(path, text):
            mentions = _SWIFT_MENTION.findall(text)
        else:
            continue
        for mention in mentions:
            if not _mention_exists(mention, paths, basenames):
                missing.add(posixpath.basename(mention))
    for name in sorted(missing):
        print(f"dangling {name}")
    print(f"dangling={len(missing)}")
    return 1 if missing else 0


def _command_rewrite(args: argparse.Namespace) -> int:
    """Replace old base names with new ones as whole names in a file list."""
    mapping = _load_map(Path(args.path_map))
    replacements = _renamed_swift_names(mapping)
    if not replacements:
        print("rewritten=0 replacements=0")
        return 0
    with Path(args.file_list).open("r", encoding="utf-8") as handle:
        files = [line.strip() for line in handle if line.strip()]
    paths = [Path(name) for name in files]
    missing = [str(path) for path in paths if not path.is_file()]
    if missing:
        print(f"error: missing file {missing[0]}", file=sys.stderr)
        return 2
    pattern = _base_name_pattern(list(replacements))
    counted = 0
    changed = 0

    def _replace(match: "re.Match[str]") -> str:
        nonlocal counted
        counted += 1
        return replacements[match.group(0)]

    for path in paths:
        # An empty newline argument keeps every line ending as it stands on disk.
        with path.open("r", encoding="utf-8", newline="") as handle:
            text = handle.read()
        new_text = pattern.sub(_replace, text)
        if new_text != text:
            with path.open("w", encoding="utf-8", newline="") as handle:
                handle.write(new_text)
            changed += 1
    print(f"rewritten={changed} replacements={counted}")
    return 0


def _command_apply(args: argparse.Namespace) -> int:
    """Run git mv for every entry, in two steps when only case changes."""
    mapping = _load_map(Path(args.path_map))
    root = Path(args.root)
    # Refuse before the first move, so a blocked target leaves no half rename.
    _count, blocked = _untracked_collisions(mapping, _tracked_files(root), root)
    if blocked:
        for line in blocked:
            print(f"error: {line}", file=sys.stderr)
        return 2
    applied = 0
    for old, new in mapping.items():
        if old == new:
            continue
        if old.lower() == new.lower():
            temporary = _temporary_name(new, root)
            first = _run_git(root, ["mv", "--", old, temporary])
            if first.returncode != 0:
                return _git_failure(first, old, temporary)
            second = _run_git(root, ["mv", "--", temporary, new])
            if second.returncode != 0:
                restored = _run_git(root, ["mv", "--", temporary, old])
                if restored.returncode != 0:
                    _git_failure(restored, temporary, old)
                return _git_failure(second, temporary, new)
        else:
            moved = _run_git(root, ["mv", "--", old, new])
            if moved.returncode != 0:
                return _git_failure(moved, old, new)
        applied += 1
        print(f"moved {old} -> {new}")
    print(f"applied={applied}")
    return 0


def _build_parser() -> argparse.ArgumentParser:
    """Build the argument parser with one subcommand per operation."""
    parser = argparse.ArgumentParser(
        description="Convert Swift file names to kebab case and audit a rename."
    )
    subcommands = parser.add_subparsers(dest="command", required=True)

    name_parser = subcommands.add_parser(
        "name", help="print the kebab-case stem"
    )
    name_parser.add_argument("stem", help="a stem or a file name")
    name_parser.set_defaults(handler=_command_name)

    map_parser = subcommands.add_parser(
        "map", help="print the rename map as JSON"
    )
    map_parser.add_argument("root", help="the git folder to inspect")
    map_parser.set_defaults(handler=_command_map)

    check_parser = subcommands.add_parser(
        "check", help="audit a rename map"
    )
    check_parser.add_argument("path_map", help="the JSON rename map")
    check_parser.add_argument("root", help="the git folder the map describes")
    check_parser.set_defaults(handler=_command_check)

    refs_parser = subcommands.add_parser(
        "refs", help="print lines that name an old file"
    )
    refs_parser.add_argument("path_map", help="the JSON rename map")
    refs_parser.add_argument("root", help="the git folder to scan")
    refs_parser.set_defaults(handler=_command_refs)

    dangling_parser = subcommands.add_parser(
        "dangling", help="print mentioned Swift files that do not exist"
    )
    dangling_parser.add_argument("root", help="the git folder to scan")
    dangling_parser.set_defaults(handler=_command_dangling)

    rewrite_parser = subcommands.add_parser(
        "rewrite", help="rewrite old base names in a file list"
    )
    rewrite_parser.add_argument("path_map", help="the JSON rename map")
    rewrite_parser.add_argument("file_list", help="one path per line")
    rewrite_parser.set_defaults(handler=_command_rewrite)

    apply_parser = subcommands.add_parser(
        "apply", help="run git mv for every entry"
    )
    apply_parser.add_argument("path_map", help="the JSON rename map")
    apply_parser.add_argument("root", help="the git folder the map describes")
    apply_parser.set_defaults(handler=_command_apply)

    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    """Run one subcommand and return its exit status."""
    parser = _build_parser()
    args = parser.parse_args(argv)
    try:
        return int(args.handler(args))
    except (OSError, RuntimeError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
