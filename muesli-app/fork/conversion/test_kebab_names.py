#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# COMPONENT: KEBAB FILE NAMES TESTS
# ───────────────────────────────────────────────────────────────

"""Tests for kebab_names.py.

Usage: python3 -I -m unittest test_kebab_names.py
"""

from __future__ import annotations

import argparse
import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Dict, List, Optional
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import kebab_names  # noqa: E402

HERE = Path(__file__).resolve().parent
TOOL = HERE / "kebab_names.py"


def run_cli(
    *arguments: str, cwd: Optional[Path] = None
) -> subprocess.CompletedProcess:
    """Run the tool with isolated Python and capture its output."""
    return subprocess.run(
        [sys.executable, "-I", str(TOOL), *arguments],
        capture_output=True,
        text=True,
        cwd=str(cwd) if cwd is not None else None,
    )


def make_repo(folder: Path, files: Dict[str, str]) -> None:
    """Create a git folder with the given files staged."""
    subprocess.run(["git", "init", "-q", str(folder)], check=True)
    for relative, content in files.items():
        path = folder / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
    subprocess.run(["git", "-C", str(folder), "add", "-A"], check=True)


def tracked_paths(folder: Path) -> List[str]:
    """Return the sorted paths git tracks in a folder."""
    completed = subprocess.run(
        ["git", "-C", str(folder), "ls-files"],
        capture_output=True,
        text=True,
        check=True,
    )
    return sorted(completed.stdout.split())


def write_map(folder: Path, mapping: Dict[str, str]) -> Path:
    """Write a rename map beside the repository in the temporary folder."""
    path = folder.parent / "rename-map.json"
    path.write_text(json.dumps(mapping), encoding="utf-8")
    return path


def last_line(text: str) -> str:
    """Return the final non-empty line of a command's output."""
    lines = [line for line in text.splitlines() if line.strip()]
    return lines[-1] if lines else ""


class RuleTest(unittest.TestCase):
    """One test per line of the kebab rule."""

    def test_rule_1_entry_files_keep_their_names(self) -> None:
        self.assertEqual("main.swift", kebab_names.kebab_name("main.swift"))
        self.assertEqual(
            "Package.swift", kebab_names.kebab_name("Package.swift")
        )
        self.assertEqual("main", kebab_names.kebab_name("main"))
        self.assertEqual("package", kebab_names.kebab_name("Package"))

    def test_rule_2_plus_splits_parts(self) -> None:
        self.assertEqual(
            "muesli-controller+dictation-formatting",
            kebab_names.kebab_name("MuesliController+DictationFormatting"),
        )

    def test_rule_3_underscore_becomes_hyphen(self) -> None:
        self.assertEqual(
            "benchmark-dictation-startup",
            kebab_names.kebab_name("benchmark_dictation_startup"),
        )

    def test_rule_4_capital_run_is_one_word(self) -> None:
        cases = {
            "MuesliCLITests": "muesli-cli-tests",
            "AIActivityRow": "ai-activity-row",
            "MedASRFrontend": "med-asr-frontend",
            "LLM": "llm",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))

    def test_rule_5_capital_after_lower_or_digit_starts_word(self) -> None:
        cases = {
            "AppState": "app-state",
            "Qwen3AsrConfig": "qwen3-asr-config",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))

    def test_rule_6_digit_never_starts_a_word(self) -> None:
        cases = {
            "Nemotron35ModelStore": "nemotron35-model-store",
            "MuesliCleanupV2Prompt": "muesli-cleanup-v2-prompt",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))

    def test_rule_7_lowercases_and_changes_case_only(self) -> None:
        self.assertEqual("models", kebab_names.kebab_name("Models"))
        self.assertEqual("models.swift", kebab_names.kebab_name("Models.swift"))

    def test_rule_8_brand_words_stay_whole(self) -> None:
        self.assertEqual(
            ("ICloud", "ChatGPT", "CoreML", "OpenAI", "LiteRT", "RoPE", "IPhone", "QoL"),
            kebab_names.BRAND_WORDS,
        )
        self.assertEqual("iphone-bridge-card", kebab_names.kebab_name("IPhoneBridgeCard"))
        self.assertEqual("qol-tests", kebab_names.kebab_name("QoLTests"))
        cases = {
            "ICloudSyncCallbackDeadlineTests": (
                "icloud-sync-callback-deadline-tests"
            ),
            "ChatGPTCodexTransportTests": "chatgpt-codex-transport-tests",
            "BodhanCoreML": "bodhan-coreml",
            "OpenAIAPISettings": "openai-api-settings",
            "Gemma4LiteRTBackend": "gemma4-litert-backend",
            "Qwen3RoPE": "qwen3-rope",
            "RoPE2": "rope2",
            "RoPEs": "ro-p-es",
            "ICloudy": "i-cloudy",
            "AICloudSync": "ai-cloud-sync",
            "iCloudSync": "i-cloud-sync",
            "ChatGpt": "chat-gpt",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))


class BrandTest(unittest.TestCase):
    """The twelve file names the brand list changes and the names it must not."""

    def test_brand_names_from_the_contract(self) -> None:
        cases = {
            "ChatGPTAuthManager": "chatgpt-auth-manager",
            "ChatGPTResponsesClient": "chatgpt-responses-client",
            "ChatGPTCodexTransportTests": "chatgpt-codex-transport-tests",
            "ICloudSyncCallbackDeadlineTests": (
                "icloud-sync-callback-deadline-tests"
            ),
            "DashboardICloudSyncButton": "dashboard-icloud-sync-button",
            "MuesliICloudSyncEngine": "muesli-icloud-sync-engine",
            "OpenAIAPISettings": "openai-api-settings",
            "OpenAITranscriptionClient": "openai-transcription-client",
            "BodhanCoreML": "bodhan-coreml",
            "Gemma4LiteRTBackend": "gemma4-litert-backend",
            "Qwen3RoPE": "qwen3-rope",
            "ChatGPTAuthTests": "chatgpt-auth-tests",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))

    def test_every_brand_stem_from_swift_files(self) -> None:
        expected = {
            "OpenAIAPISettings": "openai-api-settings",
            "Qwen3RoPE": "qwen3-rope",
            "BodhanCoreML": "bodhan-coreml",
            "ChatGPTAuthManager": "chatgpt-auth-manager",
            "ChatGPTResponsesClient": "chatgpt-responses-client",
            "DashboardICloudSyncButton": "dashboard-icloud-sync-button",
            "Gemma4LiteRTBackend": "gemma4-litert-backend",
            "MuesliICloudSyncEngine": "muesli-icloud-sync-engine",
            "OpenAITranscriptionClient": "openai-transcription-client",
            "ChatGPTAuthTests": "chatgpt-auth-tests",
            "ChatGPTCodexTransportTests": "chatgpt-codex-transport-tests",
            "ICloudSyncCallbackDeadlineTests": (
                "icloud-sync-callback-deadline-tests"
            ),
            "IPhoneBridgeCard": "iphone-bridge-card",
            "IPhoneBridgeLinks": "iphone-bridge-links",
            "QoLTests": "qol-tests",
        }
        lines = (HERE / "testdata" / "swift-files.txt").read_text(encoding="utf-8")
        stems = [Path(line.strip()).stem for line in lines.splitlines() if line.strip()]
        brand_stems = [
            stem
            for stem in stems
            if any(brand in stem for brand in kebab_names.BRAND_WORDS)
        ]
        self.assertEqual(15, len(brand_stems))
        self.assertEqual(set(expected), set(brand_stems))
        for stem in brand_stems:
            with self.subTest(stem=stem):
                result = kebab_names.kebab_name(stem + ".swift")
                self.assertEqual(expected[stem] + ".swift", result)
                words = result[: -len(".swift")].replace("+", "-").split("-")
                for brand in kebab_names.BRAND_WORDS:
                    if brand in stem:
                        self.assertIn(brand.lower(), words)

    def test_non_brand_names_keep_their_split(self) -> None:
        cases = {
            "OpenRouterAuthManager": "open-router-auth-manager",
            "FluidAudioBackend": "fluid-audio-backend",
            "HuggingFaceModelManifestResolver": (
                "hugging-face-model-manifest-resolver"
            ),
            "LocalVQEProcessor": "local-vqe-processor",
            "SenseVoiceBackend": "sense-voice-backend",
            "CoreAudioSystemRecorder": "core-audio-system-recorder",
            "iCloudSync": "i-cloud-sync",
            "ChatGpt": "chat-gpt",
            "LiteRelayClient": "lite-relay-client",
            "RoPEx": "ro-p-ex",
        }
        for stem, expected in cases.items():
            with self.subTest(stem=stem):
                self.assertEqual(expected, kebab_names.kebab_name(stem))


class CommandTest(unittest.TestCase):
    """The subcommands run against temporary git folders."""

    def test_name_command_prints_one_line(self) -> None:
        result = run_cli("name", "ChatGPTAuthManager")
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("chatgpt-auth-manager\n", result.stdout)

    def test_map_lists_tracked_swift_files(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Package.swift": "",
                    "Sources/App/ChatGPTAuthManager.swift": "",
                    "Sources/App/main.swift": "",
                    "scripts/benchmark_dictation_startup.swift": "",
                    "README.md": "",
                },
            )
            (repo / "Sources/App/Untracked.swift").write_text(
                "", encoding="utf-8"
            )
            result = run_cli("map", str(repo))
            self.assertEqual(0, result.returncode, result.stderr)
            mapping = json.loads(result.stdout)
            self.assertEqual(
                {
                    "Sources/App/ChatGPTAuthManager.swift": (
                        "Sources/App/chatgpt-auth-manager.swift"
                    ),
                    "scripts/benchmark_dictation_startup.swift": (
                        "scripts/benchmark-dictation-startup.swift"
                    ),
                },
                mapping,
            )

    def test_check_counts_renames_and_case_only(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/AppState.swift": "",
                    "Sources/App/Models.swift": "",
                },
            )
            mapped = run_cli("map", str(repo))
            self.assertEqual(0, mapped.returncode, mapped.stderr)
            map_path = write_map(repo, json.loads(mapped.stdout))
            checked = run_cli("check", str(map_path), str(repo))
            self.assertEqual(
                "renames=2 collisions=0 case-only=1",
                last_line(checked.stdout),
            )

    def test_check_counts_a_folder_collision(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/FooBar.swift": "",
                    "Sources/App/Foo-Bar.swift": "",
                },
            )
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            checked = run_cli("check", str(map_path), str(repo))
            self.assertEqual(
                "renames=2 collisions=1 case-only=1",
                last_line(checked.stdout),
            )
            self.assertEqual(1, checked.returncode, checked.stdout)

    def test_check_counts_a_target_collision(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/MuesliCore/Alpha/FooBar.swift": "",
                    "Sources/MuesliCore/Beta/foo-bar.swift": "",
                },
            )
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            checked = run_cli("check", str(map_path), str(repo))
            self.assertEqual(
                "renames=1 collisions=1 case-only=0",
                last_line(checked.stdout),
            )
            self.assertEqual(1, checked.returncode, checked.stdout)

    def test_check_counts_an_occupied_target(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/Alpha.swift": "",
                    "Sources/App/Beta.swift": "",
                },
            )
            mapping = {
                "Sources/App/Alpha.swift": "Sources/App/beta.swift",
                "Sources/App/Beta.swift": "Sources/App/alpha.swift",
            }
            map_path = write_map(repo, mapping)
            checked = run_cli("check", str(map_path), str(repo))
            self.assertEqual(
                "renames=2 collisions=2 case-only=0",
                last_line(checked.stdout),
            )
            self.assertEqual(1, checked.returncode, checked.stdout)

    def test_refs_lists_whole_name_lines(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/AppState.swift": "struct AppState {}\n",
                    "scripts/build.sh": (
                        "echo Sources/App/AppState.swift\n"
                        "echo AppState.swift\n"
                    ),
                    "notes.txt": "AppState.swift.bak\n",
                },
            )
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            refs = run_cli("refs", str(map_path), str(repo))
            self.assertEqual(0, refs.returncode, refs.stderr)
            self.assertEqual(
                ["scripts/build.sh:1", "scripts/build.sh:2"],
                [line for line in refs.stdout.splitlines() if line],
            )

    def test_dangling_finds_missing_names(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/Exists.swift": "struct Exists {}\n",
                    "Sources/App/View.swift": (
                        'let present = "ProdMissing.swift"\n'
                        '// let comment = "ProdCommentMissing.swift"\n'
                    ),
                    "Tests/AppTests/ExistsTests.swift": (
                        'let present = "Exists.swift"\n'
                        'let absent = "Missing.swift"\n'
                        '// let comment = "CommentMissing.swift"\n'
                        '/* let block = "BlockMissing.swift" */\n'
                    ),
                    "project.yml": (
                        "sources:\n"
                        "  - Sources/App/Exists.swift\n"
                        "  - Sources/App/Absent.swift\n"
                        "  - Sources/App/Generated.swift\n"
                        "  - Sources/Other/Exists.swift\n"
                        "  - Backup.swift.bak\n"
                    ),
                    "scripts/build.sh": (
                        "swift build Sources/App/Exists.swift\n"
                        "# Sources/App/AlsoGone.swift\n"
                        "echo Backup.swift.bak\n"
                    ),
                    "scripts/check.py": 'MISSING = "ScriptMissing.swift"\n',
                    "data.json": '{"file": "DataMissing.swift"}\n',
                    "README.md": "DocMissing.swift\n",
                },
            )
            generated = repo / "Sources/App/Generated.swift"
            generated.write_text("struct Generated {}\n", encoding="utf-8")
            result = run_cli("dangling", str(repo))
            self.assertEqual(1, result.returncode, result.stdout)
            self.assertEqual("dangling=5", last_line(result.stdout))
            names = {
                line.split(" ", 1)[1]
                for line in result.stdout.splitlines()
                if line.startswith("dangling ")
            }
            self.assertEqual(
                {
                    "Absent.swift",
                    "AlsoGone.swift",
                    "Exists.swift",
                    "Missing.swift",
                    "ScriptMissing.swift",
                },
                names,
            )

    def test_dangling_checks_a_path_qualified_mention(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/Other/Exists.swift": "struct Exists {}\n",
                    "project.yml": (
                        "sources:\n"
                        "  - Sources/App/Exists.swift\n"
                    ),
                },
            )
            result = run_cli("dangling", str(repo))
            self.assertEqual(1, result.returncode, result.stdout)
            self.assertEqual("dangling=1", last_line(result.stdout))
            self.assertEqual(
                ["dangling Exists.swift"],
                [
                    line
                    for line in result.stdout.splitlines()
                    if line.startswith("dangling ")
                ],
            )

    def test_rewrite_replaces_whole_base_names(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            notes = (
                "Sources/App/ChatGPTAuthManager.swift\n"
                "ChatGPTAuthManager.swift\n"
                "XChatGPTAuthManager.swift\n"
                "ChatGPTAuthManagerX.swift\n"
                "ChatGPTAuthManager\n"
                "A.swift\n"
                "A.swift.bak\n"
            )
            make_repo(
                repo,
                {
                    "Sources/App/A.swift": "",
                    "Sources/App/ChatGPTAuthManager.swift": "",
                    "notes.txt": notes,
                },
            )
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            file_list = Path(temporary) / "files.txt"
            file_list.write_text(str(repo / "notes.txt"), encoding="utf-8")
            rewritten = run_cli("rewrite", str(map_path), str(file_list))
            self.assertEqual(0, rewritten.returncode, rewritten.stderr)
            self.assertEqual(
                "Sources/App/chatgpt-auth-manager.swift\n"
                "chatgpt-auth-manager.swift\n"
                "XChatGPTAuthManager.swift\n"
                "ChatGPTAuthManagerX.swift\n"
                "ChatGPTAuthManager\n"
                "a.swift\n"
                "A.swift.bak\n",
                (repo / "notes.txt").read_text(encoding="utf-8"),
            )

    def test_apply_renames_files(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {
                    "Sources/App/AppState.swift": "struct AppState {}\n",
                    "Sources/App/Models.swift": "enum Models {}\n",
                    "Sources/App/ChatGPTAuthManager.swift": (
                        "final class ChatGPTAuthManager {}\n"
                    ),
                    "Sources/App/main.swift": "print(1)\n",
                },
            )
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            applied = run_cli("apply", str(map_path), str(repo))
            self.assertEqual(0, applied.returncode, applied.stderr)
            self.assertEqual(
                [
                    "Sources/App/app-state.swift",
                    "Sources/App/chatgpt-auth-manager.swift",
                    "Sources/App/main.swift",
                    "Sources/App/models.swift",
                ],
                tracked_paths(repo),
            )
            self.assertEqual(
                "enum Models {}\n",
                (repo / "Sources/App/models.swift").read_text(encoding="utf-8"),
            )

    def test_apply_handles_a_case_only_rename(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {"Sources/App/Models.swift": "enum Models {}\n"},
            )
            mapped = run_cli("map", str(repo))
            mapping = json.loads(mapped.stdout)
            self.assertEqual(
                {"Sources/App/Models.swift": "Sources/App/models.swift"},
                mapping,
            )
            map_path = write_map(repo, mapping)
            applied = run_cli("apply", str(map_path), str(repo))
            self.assertEqual(0, applied.returncode, applied.stderr)
            self.assertEqual(
                ["Sources/App/models.swift"], tracked_paths(repo)
            )
            self.assertEqual(
                "enum Models {}\n",
                (repo / "Sources/App/models.swift").read_text(encoding="utf-8"),
            )
            leftovers = list((repo / "Sources/App").glob("*.kebab-tmp*"))
            self.assertEqual([], leftovers)

    def test_apply_case_only_rename_uses_two_steps(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {"Sources/App/Models.swift": "enum Models {}\n"},
            )
            mapping = {"Sources/App/Models.swift": "Sources/App/models.swift"}
            map_path = write_map(repo, mapping)
            calls: List[List[str]] = []

            def fake_run(
                root: Path, arguments: List[str]
            ) -> subprocess.CompletedProcess:
                if arguments[0] == "ls-files":
                    return subprocess.CompletedProcess(
                        ["git"], 0, "Sources/App/Models.swift\0", ""
                    )
                calls.append(list(arguments))
                return subprocess.CompletedProcess(
                    ["git", "-C", str(root), *arguments], 0, "", ""
                )

            with mock.patch.object(
                kebab_names, "_run_git", side_effect=fake_run
            ), contextlib.redirect_stdout(io.StringIO()):
                applied = kebab_names._command_apply(
                    argparse.Namespace(path_map=str(map_path), root=str(repo))
                )
            self.assertEqual(0, applied)
            self.assertEqual(2, len(calls))
            self.assertEqual(
                [
                    "mv",
                    "--",
                    "Sources/App/Models.swift",
                    "Sources/App/models.swift.kebab-tmp",
                ],
                calls[0],
            )
            self.assertEqual(
                [
                    "mv",
                    "--",
                    "Sources/App/models.swift.kebab-tmp",
                    "Sources/App/models.swift",
                ],
                calls[1],
            )

    def test_apply_restores_the_old_name_when_the_second_move_fails(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {"Sources/App/Models.swift": "enum Models {}\n"},
            )
            mapping = {"Sources/App/Models.swift": "Sources/App/models.swift"}
            map_path = write_map(repo, mapping)
            calls: List[List[str]] = []
            statuses = [0, 1, 0]

            def fake_run(
                root: Path, arguments: List[str]
            ) -> subprocess.CompletedProcess:
                if arguments[0] == "ls-files":
                    return subprocess.CompletedProcess(
                        ["git"], 0, "Sources/App/Models.swift\0", ""
                    )
                calls.append(list(arguments))
                status = statuses[len(calls) - 1]
                error = "target already exists" if status else ""
                return subprocess.CompletedProcess(
                    ["git", "-C", str(root), *arguments], status, "", error
                )

            with mock.patch.object(
                kebab_names, "_run_git", side_effect=fake_run
            ), contextlib.redirect_stdout(
                io.StringIO()
            ), contextlib.redirect_stderr(io.StringIO()):
                applied = kebab_names._command_apply(
                    argparse.Namespace(path_map=str(map_path), root=str(repo))
                )
            self.assertEqual(2, applied)
            self.assertEqual(3, len(calls))
            self.assertEqual(
                [
                    "mv",
                    "--",
                    "Sources/App/models.swift.kebab-tmp",
                    "Sources/App/Models.swift",
                ],
                calls[2],
            )

    def test_swift_files_list_has_zero_collisions(self) -> None:
        lines = [
            line.strip()
            for line in (HERE / "testdata" / "swift-files.txt").read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        self.assertTrue(lines)
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(repo, {line: "" for line in lines})
            mapped = run_cli("map", str(repo))
            self.assertEqual(0, mapped.returncode, mapped.stderr)
            mapping = json.loads(mapped.stdout)
            self.assertEqual(len(lines) - 3, len(mapping))
            map_path = Path(temporary) / "rename-map.json"
            map_path.write_text(mapped.stdout, encoding="utf-8")
            checked = run_cli("check", str(map_path), str(repo))
            summary = last_line(checked.stdout)
            self.assertRegex(
                summary,
                r"^renames=\d+ collisions=0 case-only=\d+$",
            )
            self.assertEqual(0, checked.returncode, checked.stdout)

    def test_rewrite_keeps_crlf_line_endings(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(repo, {"Sources/App/AppState.swift": ""})
            script = repo / "build.sh"
            script.write_bytes(b"echo AppState.swift\r\necho done\r\n")
            mapped = run_cli("map", str(repo))
            map_path = write_map(repo, json.loads(mapped.stdout))
            file_list = Path(temporary) / "files.txt"
            file_list.write_text(str(script), encoding="utf-8")
            rewritten = run_cli("rewrite", str(map_path), str(file_list))
            self.assertEqual(0, rewritten.returncode, rewritten.stderr)
            self.assertEqual(
                b"echo app-state.swift\r\necho done\r\n", script.read_bytes()
            )

    def test_untracked_file_at_a_new_name_is_a_collision(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(
                repo,
                {"Sources/App/Alpha.swift": "", "Sources/App/BetaFile.swift": ""},
            )
            (repo / "Sources/App/beta-file.swift").write_text("", encoding="utf-8")
            mapped = run_cli("map", str(repo))
            map_path = Path(temporary) / "rename-map.json"
            map_path.write_text(mapped.stdout, encoding="utf-8")

            checked = run_cli("check", str(map_path), str(repo))
            self.assertEqual(1, checked.returncode, checked.stderr)
            self.assertIn(
                "collision untracked Sources/App/BetaFile.swift"
                " -> Sources/App/beta-file.swift",
                checked.stdout,
            )
            self.assertEqual(
                "renames=2 collisions=1 case-only=1", last_line(checked.stdout)
            )

            applied = run_cli("apply", str(map_path), str(repo))
            self.assertEqual(2, applied.returncode, applied.stdout)
            self.assertIn("collision untracked", applied.stderr)
            self.assertNotIn("moved ", applied.stdout)
            self.assertEqual(
                ["Sources/App/Alpha.swift", "Sources/App/BetaFile.swift"],
                tracked_paths(repo),
            )

    def test_map_renames_a_path_the_exclusion_list_names(self) -> None:
        folder = next(
            line.strip()
            for line in (HERE / "exclusions.txt").read_text(encoding="utf-8").splitlines()
            if line.strip().endswith("/") and not line.startswith("#")
        )
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            make_repo(repo, {folder + "VendoredPart.swift": ""})
            mapped = run_cli("map", str(repo))
            self.assertEqual(
                {folder + "VendoredPart.swift": folder + "vendored-part.swift"},
                json.loads(mapped.stdout),
            )


    def test_target_and_test_source_are_found_under_lowercase_folders(self) -> None:
        self.assertEqual(
            "native/pkg/sources/app",
            kebab_names._swiftpm_target("native/pkg/sources/app/app-state.swift"),
        )
        self.assertEqual(
            "native/pkg/tests/app-tests",
            kebab_names._swiftpm_target("native/pkg/tests/app-tests/sample.swift"),
        )
        self.assertEqual(
            "native/pkg/Sources/App",
            kebab_names._swiftpm_target("native/pkg/Sources/App/AppState.swift"),
        )
        self.assertTrue(
            kebab_names._is_test_source("native/pkg/tests/app-tests/sample.swift")
        )
        self.assertFalse(
            kebab_names._is_test_source("native/pkg/sources/app/sample.swift")
        )

    def test_folder_that_only_contains_a_target_word_is_no_target(self) -> None:
        for path in (
            "native/pkg/resources/app/app-state.swift",
            "native/pkg/test-sources/app/app-state.swift",
            "native/pkg/latests/app/app-state.swift",
            "scripts/app-state.swift",
        ):
            self.assertIsNone(kebab_names._swiftpm_target(path), path)

    def test_refs_and_rewrite_skip_folders_and_files_that_kept_their_name(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / "repo"
            notes = (
                "import MuesliCore\n"
                "swift build --product MuesliCore\n"
                "open AppState.swift\n"
                "open main.swift\n"
            )
            make_repo(repo, {"notes.txt": notes})
            map_path = write_map(
                repo,
                {
                    "native/Sources/MuesliCore": "native/sources/muesli-core",
                    "native/Sources/MuesliCore/AppState.swift": (
                        "native/sources/muesli-core/app-state.swift"
                    ),
                    "native/Sources/MuesliCore/main.swift": (
                        "native/sources/muesli-core/main.swift"
                    ),
                    "native/Sources/MuesliCore/Info.plist": (
                        "native/sources/muesli-core/Info.plist"
                    ),
                },
            )
            refs = run_cli("refs", str(map_path), str(repo))
            self.assertEqual(0, refs.returncode, refs.stderr)
            self.assertEqual(
                ["notes.txt:3"], [line for line in refs.stdout.splitlines() if line]
            )
            file_list = Path(temporary) / "files.txt"
            file_list.write_text(str(repo / "notes.txt"), encoding="utf-8")
            rewritten = run_cli("rewrite", str(map_path), str(file_list))
            self.assertEqual(0, rewritten.returncode, rewritten.stderr)
            self.assertEqual(
                "import MuesliCore\n"
                "swift build --product MuesliCore\n"
                "open app-state.swift\n"
                "open main.swift\n",
                (repo / "notes.txt").read_text(encoding="utf-8"),
            )


if __name__ == "__main__":
    unittest.main()
