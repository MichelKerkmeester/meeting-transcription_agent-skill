---
title: "Muesli Fork: Pin, Patches and Repin"
description: "The upstream pin and the source patches behind muesli-app/, plus the commands that repin, build and install the fork."
trigger_phrases:
  - "muesli fork readme"
  - "muesli repin"
  - "muesli fork patches"
  - "muesli-app source pin"
---

# Fork

> The pin and the patches behind `muesli-app/`, plus the commands that show, repin, build and install it.

## 1. OVERVIEW

`muesli-app/fork/` is the fork layer: the only part of `muesli-app/` that upstream does not ship. It holds the pin that names a single release, the patches that describe what this repo changes and the list of upstream paths this repo drops.

The rest of `muesli-app/` holds upstream source at that pin with every patch applied, so the app can be read and built from this repo alone. It carries no upstream history, because the tree is exported with `git archive` at the pinned tag.

That rest is generated. A repin rebuilds it from the upstream tag plus the patches in `fork/patches/`, then carries `fork/` across into the new tree. A hand edit anywhere else in `muesli-app/` is lost on the next repin. Edit a patch, never the tree.

Upstream's own agent files are not kept. `CLAUDE.md` repeats `AGENTS.md`, and the two skills under `skills/` are covered by this system's skill: the CLI contract lives in [`../../references/cli-capabilities.md`](../../references/cli-capabilities.md), and the build rules live in this file. The remove list in the pin drops both paths again on every repin.

Upstream ships under the MIT license, with an Apache-2.0 notice for the vendored FluidAudio code. Both files stay in `muesli-app/`.

---

## 2. KEY FILES

| File | What it holds |
| --- | --- |
| [`UPSTREAM.json`](./UPSTREAM.json) | The pin: `repository`, `tag`, `commit` and `pinned_on`. Today that is `v0.8.6` at commit `ecc2af265409168ea52c1eb10cc46403cd7212f6`, pinned on 2026-12-04. Its `remove` list names the upstream paths a repin drops, today `CLAUDE.md` and `skills`. A path in that list must be relative, carry no `..` and sit outside `fork/`. |
| [`patches/0001-auto-record-detected-meetings.patch`](./patches/0001-auto-record-detected-meetings.patch) | The behavior change. A detected meeting starts recording at once on the platforms the config lists, instead of waiting for a click on the detection prompt. It touches `Models.swift`, `MuesliController.swift` and `ModelsTests.swift`. |
| [`patches/0002-drop-link-to-removed-agent-skill.patch`](./patches/0002-drop-link-to-removed-agent-skill.patch) | Drops the sentence in upstream's `README.md` that links to `skills/muesli-agent/SKILL.md`, because the remove list drops that skill. It touches `README.md` only. |
| [`patches/0003-harden-meeting-hook-runner.patch`](./patches/0003-harden-meeting-hook-runner.patch) | Hardens the meeting hook runner. The log line reports the exit status the process reports, the hook log rotates past 1 MiB into `meeting-hook.log.1`, and the payload gains the optional keys `title`, `startedAt`, `durationSeconds` and `source`. On a timeout the runner signals the hook's whole process group, first SIGTERM and then SIGKILL, when the hook leads that group, so a child that ignores SIGTERM does not survive. A hook that leaves its group keeps running. The stderr read is bounded to 1 second, so a child that the hook leaves behind loses stderr 1 second after the hook ends, and the outcome line no longer waits for it. The payload is written off the calling thread, so a hook that never reads its input still times out and one that closes it early still logs its exit status. It touches `MeetingHookRunner.swift`, `MuesliController.swift` and the two hook test files. |
| [`patches/0004-dictionary-threshold-and-import-diagnostics.patch`](./patches/0004-dictionary-threshold-and-import-diagnostics.patch) | Makes the dictionary threshold control honest and the import readable. The slider, the text field and the model share one range of 70 to 95 percent, `CustomWord.thresholdRange`, and the slider end label reads 95%. An import says how many thresholds it adjusted to that range, and a file that cannot be read names the cause: not JSON, the wrong shape, or an entry number with a missing or invalid field. An import that cannot be saved says `Could not save the imported dictionary to config.json. The entries stay active until Muesli quits.` An imported entry with no replacement keeps the replacement the dictionary already holds, and an empty string still clears it. It touches `CustomWordMatcher.swift`, `CustomWordDictionary.swift`, `DictionaryView.swift`, `DictionaryFileOperations.swift` and three test files. |
| [`patches/0005-global-search-terms-and-cli-search.patch`](./patches/0005-global-search-terms-and-cli-search.patch) | Makes a multi-word global search match every document that holds all its words in any position, and adds the read-only command `muesli-cli meetings search`. Each word is quoted and required, a part in double quotes stays one phrase and operator characters read as plain words. The command opens the database read-only, installs no schema and reports a missing index with a fix. `muesli-cli meetings search` with a `--db` path that has no file fails with `database_unavailable`, the message `No Muesli database exists at <path>.` and the fix `Check the --db path, or open Muesli once so it creates the library.` instead of printing an empty result. The chat history lookup keeps its literal phrase. It touches `GlobalSearchIndex.swift`, `GlobalSearchService.swift`, `MuesliCLI.swift`, two search test files and the new `ForkQueryPlanTests.swift`. |
| [`patches/0006-template-transfer-and-snapshot-fallback.patch`](./patches/0006-template-transfer-and-snapshot-fallback.patch) | Lets the templates manager export custom meeting templates to a JSON file and import them back. The file is an array of name, prompt and icon with no ids, and an import also reads an app config file. An import adds new names, updates a changed prompt or icon in place and skips identical or empty entries, then states the counts. The import message names the templates whose prompt or icon it replaced, as ` Replaced the prompt or icon of: <names>.` with at most five names and then ` and <N> more`. A second import while one runs is refused and returns no message. An import that cannot be saved says `Could not save the imported templates to config.json. They stay active until Muesli quits.` A re-summarize now keeps a stored template prompt when the stored name is missing. It touches `MeetingTemplates.swift`, `MeetingTemplatesManagerView.swift`, one test file and adds `CustomMeetingTemplateCodec.swift`, `MeetingTemplateFileOperations.swift` and two test files. |
| [`patches/0007-late-calendar-auto-record.patch`](./patches/0007-late-calendar-auto-record.patch) | Lets calendar auto-record act on an event that started up to ten minutes ago, instead of only within 90 seconds. The wider window applies to calendar auto-record only and never reaches past the event's end. The start prompt and the recording conflict notice keep the 90 second window. The set of handled events lives in memory, so a relaunch inside the ten minutes can record the same meeting again. The patch was renamed from its older Chime name because the Chime detection half was dropped, and the patch holds no Chime code. It touches `ScheduledMeetingNotificationPolicy.swift`, `MuesliController.swift` and `MeetingNotificationControllerTests.swift`. |
| [`patches/0008-summary-output-language-and-length-guard.patch`](./patches/0008-summary-output-language-and-length-guard.patch) | Adds two config keys for meeting summaries, set in `config.json` with Muesli closed. `meeting_summary_output_language` is empty by default. When set, it ends the summary system prompt with `Write the notes in <language>.`, with the value trimmed and cut to 40 characters. `meeting_summary_max_transcript_characters` is 0 by default, which means no cap. A positive value sends only the first 60 percent and the last 40 percent of that many characters, with the line `[... N characters omitted ...]` between them and one stderr line that states N. A cap under 200 counts as 200. The cap counts its marker inside the cap, so a cap of 1,000 on a longer transcript sends 579 leading and 386 trailing characters around a marker that names the characters not sent, 1,000 characters in all. A summary made from a capped transcript ends with the line `> Summary made from a capped transcript: N characters were not sent to the model.` With both keys at their defaults the prompts do not change. The keys have no settings screen and no entry in `settings.json`, and `muesli-cli transcribe --summarize` does not read them. It touches `MeetingSummaryClient.swift`, `Models.swift`, `MeetingSummaryClientTests.swift` and `ModelsTests.swift`. |
| [`patches/0009-auto-export-overwrite-and-log-rotation.patch`](./patches/0009-auto-export-overwrite-and-log-rotation.patch) | Makes a repeated export of the same meeting replace its earlier export file instead of adding a numbered copy, and rotates the export log. It diverges from upstream on purpose. Upstream appends a numeric suffix to a repeated export, and this fork replaces the earlier file of the same meeting, because the operator resumes finished meetings. A small index, `meeting-markdown-export-index.json` in the support folder, maps each meeting id and format to the path last written, the kind of content (notes, transcript or full meeting) and the size and modification time of the file as written. It holds no title and no meeting text. An entry from an older index has no kind, so it is never replaced. A file is replaced only when the entry's kind equals the kind of the new export, the file is a regular file in the current export folder and it still has the recorded size and modification time. The check runs again right before the swap. In every other case the file is written under the old no-overwrite rule, so a copy the operator moved, edited or replaced is never touched, a symbolic link is never written through and another meeting's file is never replaced. A replacement that fails is logged with the old and the new path, the index keeps the old entry and the export goes to a new numbered file. The log names each replaced path. A PDF renders to a hidden temporary file in the export folder and moves into place, so it is never read into memory. The bytes of a first export do not change, and `MeetingExporter.swift` is not touched. `meeting-markdown-export.log` moves to `meeting-markdown-export.log.1` once it passes 1 MiB. The new generation is staged under a temporary name first, so a rotation that fails keeps the older generation and the log and writes one line saying so. Known limits: a tool that edits a file in place and then restores its size and modification time goes unseen. A Markdown replace needs the system replacement folder on the export volume, so on a network or external volume without one the replace fails, is logged and the export goes to a numbered copy. The few microseconds between the last check and the swap stay open. The patch rewrites the upstream tests `collisionAppendsSuffix` and `concurrentExportsReserveDistinctDestinations` on purpose, so a repin conflicts there when upstream edits them. Keep the fork's version of both then. It touches `MeetingMarkdownAutoExporter.swift` and `MeetingMarkdownAutoExporterTests.swift`. |
| [`patches/0010-system-diarization-failure-signal.patch`](./patches/0010-system-diarization-failure-signal.patch) | Makes a silent failure visible. When system audio speaker labeling fails, the app used to drop the error and label every remote line Others with no trace of why. The patch catches the error, writes one stderr line that starts `[meeting] system diarization failed:` and appends one line with the time and the privacy-safe reason to `meeting-diarization-failures.log` in the Muesli support folder. The log is written whether or not the `MeetingDiagnostics.enabled` flag file exists. No transcript label changes, a failed log write never fails the meeting and the log has no rotation because a failure is rare and a line is about 150 bytes. The catch follows upstream's microphone branch in `MeetingSession.swift` (Muesli-HQ/muesli PR #636, commits `4070432da3` and `8206adba74`) and the append follows upstream's `MeetingHookRunner.writeLog` (PR #67, commit `50a4963120`), both under upstream's MIT license. Upstream PR #648 replaces the lines this patch changes, so drop this patch at the first repin after it lands. It touches `MeetingSession.swift` and `MeetingSessionDiagnosticsTests.swift` and adds `SystemDiarizationFailureLog.swift`. |
| [`patches/0011-defer-forced-chunk-rotation-to-speech-end.patch`](./patches/0011-defer-forced-chunk-rotation-to-speech-end.patch) | Stops the forced audio chunk cut from splitting a word. The VAD controller cut a chunk at 5 seconds whatever was being said, so half a word went to one transcription call and half to the next. The cut now waits for the next end of speech when speech is active at the maximum, and happens at once during silence, as before. A cut that waits is forced 3 seconds later, so a chunk is at most 8 seconds long. The controller tracks speech from the VAD start and end events, and stopping or starting clears a waiting cut, and so does `notifyRotation`, which nothing calls yet. The live transcript can lag up to 3 seconds more than before. It touches `StreamingVadController.swift` and `StreamingVadControllerTests.swift`. |
| [`patches/0012-meeting-chat-excerpt-cap-and-stop-words.patch`](./patches/0012-meeting-chat-excerpt-cap-and-stop-words.patch) | Filters meeting chat question words by the question's own language. Chat dropped 28 English function words from a question and kept every function word of any other language, so a Dutch question matched almost every passage. The question language is now detected on the question alone. At a confidence of 0.6 or more, the matching list of the Insights stop-word table is added to the English words. An English or unsure question gets exactly the tokens it got before, and the English list of that table is never added. The table gains a Dutch list, which the Insights word cloud and the `stop_words` table of the chat history SQL use too, and each of the question and its two prior questions is detected and filtered on its own. The name still says excerpt cap, but the cap half was dropped and the 12,000 byte limit and the chat client are untouched. It touches `MeetingChatRetrieval.swift`, `InsightsWordAnalyzer.swift` and their tests. |
| [`patches/0013-meeting-custom-words.patch`](./patches/0013-meeting-custom-words.patch) | Applies the personal dictionary to meeting transcripts and live captions. Until now the dictionary only worked in dictation, because both meeting functions skip it on purpose and nothing ran it on a meeting. The saved transcript of a live meeting, a re-transcription and an audio import now pass through the dictionary once, line by line, after stitching and speaker formatting. A line keeps its timestamp, its speaker label and its line break, and only the text after the label is replaced. Committed live caption lines show the replaced text, while the stored checkpoints and the partial lines keep the engine's text. A Whisper meeting model also gets a vocabulary prompt of whole dictionary terms within 32 tokens, bound to meeting decodes only, so dictation carries none. The budget follows `WhisperVocabularyPrompt.swift` of Meeting Transcriber, `github.com/pasrom/meeting-transcriber`, under its MIT licence, `Copyright (c) 2025 pasrom`. Parakeet vocabulary boosting is not built and the patch adds no model download. It adds `MeetingVocabulary.swift` and its test file `MeetingVocabularyTests.swift` and touches `MeetingSession.swift`, `MuesliController.swift`, `AudioFileImportController.swift`, `TranscriptionRuntime.swift` and `WhisperCppBackend.swift`. |
| [`patches/0014-dictionary-sort-filter-tags.patch`](./patches/0014-dictionary-sort-filter-tags.patch) | Makes the Dictionary screen browsable. The screen gains a search box, a sort menu, filters for replacement, threshold and tag, a word count and tags shown as chips, plus selection of the shown words, a bulk delete that asks for confirmation, a bulk add of one tag and an empty state with a Clear filters button. A dictionary entry may now carry two optional fields, `added_at` and `tags`. Word matching is unchanged. Upstream Muesli and a build without this patch read such an entry and write it back without the two fields. It adds `CustomWordMetadata.swift`, `DictionaryBrowser.swift` and `DictionaryBrowserViews.swift` plus the test files `CustomWordMetadataTests.swift` and `DictionaryBrowserTests.swift`, and touches `CustomWordMatcher.swift`, `CustomWordDictionary.swift`, `DictionaryView.swift` and `MuesliController.swift`. |
| [`patches/0015-matcher-corpus-tests.patch`](./patches/0015-matcher-corpus-tests.patch) | Adds the matcher corpus, a table of text rows run through `CustomWordMatcher.apply`. Each row carries a baseline string, which is what the matcher returns today defects included, and a desired string. The suite asserts the baseline and reports precision, recall and F1 per class against the desired string, so each later matcher fix moves rows from baseline to desired. It adds the test file `CustomWordCorpusTests.swift` and nothing else, so the app binary is unchanged. |
| [`patches/0016-meeting-vocabulary-corpus-tests.patch`](./patches/0016-meeting-vocabulary-corpus-tests.patch) | Adds the meeting layer corpus, cases through `MeetingVocabulary.apply` and `liveLine` for speaker prefixes, line breaks, deletes, doubled output and segments split across two captions. Pairs of segments run both ways, each alone as the captions do and joined by `TranscriptFormatter.merge` as the saved text does. The suite asserts the baseline and reports a second pass number per case. It adds the test file `MeetingVocabularyCorpusTests.swift` and nothing else, so the app binary is unchanged. |
| [`settings.json`](./settings.json) | The settings the fork needs in Muesli's config, today `{"auto_record_detected_meeting_platforms": ["slack"]}`. `install` adds a key only when the config does not set it yet, and `build` and `install` check that the binary knows every key. |
| [`markers.json`](./markers.json) | It maps a patch file name to one string literal of 16 bytes or more that only that patch adds. The build check fails when a marker is in no file of `Contents/MacOS/` of the staged app, which proves the patch landed in the binary. The check fails too when the file cannot be read, holds no entry or holds a marker under 16 bytes. A patch with no entry is skipped, and dropping a patch means dropping its entry. Today eleven patches have an entry, 0003, 0004, 0005, 0006, 0008, 0009, 0010, 0011, 0012, 0013 and 0014, 0007 has none because it adds constants and no literal, and 0015 and 0016 have none because they add test files only. |
| [`code-conventions.md`](./code-conventions.md) | The code conventions of the fork: the header, the comment rules, the section dividers and the kebab-case rule for Swift file names with its six brand words. A worker that converts a file reads this document and nothing else. |
| [`conversion/`](./conversion/) | The tools of the code convention conversion. `logic_diff.py` proves that a change touches comments and whitespace only. `convention_check.py` counts what is left to convert, `apply_mechanical.py` makes the edits that need no judgement, `plan_slices.py` cuts a file list into slices and `kebab_names.py` holds the file name rule. `exclusions.txt` lists the paths no conversion edits. See [`conversion/README.md`](./conversion/README.md). |

Each patch is written with `git diff --full-index`, so a three-way apply can merge around upstream's own changes to the same files. A patch survives a repin in one of two ways. It applies cleanly, or the rehearsal stops and names the files that conflict.

Apart from the seven files the remove list drops, the README line patch 0002 removes and the differences patches 0003 and later add, the tree in `muesli-app/` matches the fork build it replaced byte for byte. Upstream at `v0.8.6` carries no `.gitattributes` and no symlinks.

---

## 3. ENTRYPOINTS

Run every command from the system folder. All four live in one script.

```bash
bash scripts/fork.sh status
bash scripts/fork.sh repin latest
bash scripts/fork.sh repin v0.8.6 --no-test
bash scripts/fork.sh build
bash scripts/fork.sh install
```

**`status`** reads the pin, the newest upstream release tag and the installed app. It writes nothing. On this repo it prints:

```text
pin       v0.8.6 (ecc2af265409), 14 patch(es), 2 removed path(s)
upstream  v0.8.6, up to date
```

An installed app adds an `installed` line with its version, its build kind (fork or upstream) and its team. A staged build adds a `staged` line. A pin that matches the newest release exits 0.

**`repin`** takes `latest` or a tag, plus an optional `--no-test`. `latest` resolves the newest `vX.Y.Z` release tag and skips preprod and alpha tags, because those carry a suffix.

The run rehearses outside the repo first, in `~/Library/Caches/muesli-fork/repin-<tag>/`. It shallow clones the target tag, fetches the old tag so the three-way merge has its blobs, applies each patch with `git apply --3way` and commits it, then refreshes each patch against the new tag. It drops the paths in the remove list and stops if upstream ships a `fork/` folder of its own. Only when every patch applies does it build the new tree, copy `fork/` into it with the refreshed patches and the updated pin, then swap the whole of `muesli-app/` at once. The swap runs in `swap_tree`, which keeps the old tree at `repin-<tag>/previous-tree` in the cache until the move works and puts it back when the move fails, so a failed swap never leaves `muesli-app/` empty. Then it runs the suites in the `TEST_FILTERS` list of `scripts/fork.sh`, unless `--no-test`. The list also holds `AppConfigAppearanceTests`, `MeetingSummaryBackendTests`, `MeetingResummarizationPolicyTests` and `MeetingTemplateResolutionTests`. `ModelsTests` is left out on purpose, because two upstream tests in it print a decimal comma under some locales.

`repin` refuses with exit 2 while anything under `muesli-app/` holds uncommitted changes, `fork/UPSTREAM.json` included. It also refuses with exit 2 when the patch folder differs from the committed set, which means a patch file was added or deleted on disk. The message is `patch folder differs from the committed set` and it lists the paths. A changed patch file is still allowed, because resolving a conflict saves one. When the pin already matches the target, the run prints `Already pinned` with the tag and exits 0.

**`build`** builds from a copy at `~/Library/Caches/muesli-fork/src`, which leaves out `fork/`. Upstream's scripts write into their own tree, and `muesli-app/` sits in a cloud-synced folder, so the copy keeps this repo clean. It builds the LocalVQE runtime there when it is missing and signs with the first "Apple Development" identity or `MUESLI_SIGN_IDENTITY`. The signed app is staged in `~/Library/Caches/muesli-fork/stage/`.

`build` drives two upstream scripts. It always runs `scripts/build_native_app.sh release`, and it runs `scripts/build_localvqe.sh` when the runtime is missing. Read both before changing build behavior. The build signs with `scripts/MuesliLocalOnly.entitlements`, so the staged app carries no iCloud or APNs entitlement.

The gate list `TEST_FILTERS` in `scripts/fork.sh` also holds four guard suites: `ComputerUseSettingsTests`, `UpdateFailureGuidanceTests`, `FeedbackCaptureTranscriptTests` and `MeetingRecordingWriterTests`. Each opens source files by name and asserts on their text, so the gate fails when a change to a comment or a file name breaks one.

The check after a build covers six things: the deep signature, the bundle ID `com.muesli.app`, an empty `SUFeedURL`, a complete LocalVQE runtime, every fork setting known to the binary and the fork markers of `markers.json`. The ok line it prints ends with `fork settings, fork markers`. No identity is hardcoded, because this repo is public.

**`install`** refuses while Muesli runs, because when to quit is the operator's call. It verifies the staged app, then writes two dated backups:

```text
~/Library/Application Support/muesli-fork/backups/Muesli-<stamp>.app
~/Library/Application Support/Muesli/config-backup-<stamp>.json
```

The stamp is the date and time of the install, to the minute. The install then replaces `/Applications/Muesli.app`, adds the fork settings the config does not set yet, launches the app and prints a one-line undo.

```bash
rm -rf '/Applications/Muesli.app' && ditto '<app-backup>' '/Applications/Muesli.app' && cp -p '<config-backup>' "$HOME/Library/Application Support/Muesli/config.json"
```

Three environment variables change where the work lands and who signs it.

| Variable | What it does |
| --- | --- |
| `MUESLI_FORK_CACHE` | Build cache, staging and rehearsals. Defaults to `~/Library/Caches/muesli-fork`. |
| `MUESLI_FORK_BACKUP_DIR` | App backups. Defaults to `~/Library/Application Support/muesli-fork/backups`. |
| `MUESLI_SIGN_IDENTITY` | The signing identity. Defaults to the first "Apple Development" identity. |

Every command works under that one cache. `src` holds the build copy, `spm/release` and `spm/test` hold SwiftPM output, `stage` holds the signed app and `repin-<tag>` holds a rehearsal. Run one fork command at a time. When you run SwiftPM by hand in the copy, pass `--scratch-path` or set `MUESLI_SWIFTPM_SCRATCH_PATH`, so two builds never share a scratch path.

| Exit code | Meaning |
| --- | --- |
| `0` | Done, or already at the requested pin |
| `1` | A step failed: a patch conflict, a failed test, build or check |
| `2` | Refused before any change: bad usage, uncommitted work, Muesli running |

### A second app beside the fork

`fork.sh` has no lane option and always builds `com.muesli.app`. To run a second build beside the installed fork, use upstream's `scripts/dev-test.sh` from the build copy. With no flag it builds `MuesliDev` with bundle ID `com.muesli.dev` and installs it to `/Applications/MuesliDev.app`. Its data lives in its own support folder, `~/Library/Application Support/MuesliDev`. `--lane A`, `B` or `C` builds `MuesliDevA`, `MuesliDevB` or `MuesliDevC`, with bundle IDs `com.muesli.dev.a`, `.b` and `.c` and matching support folders.

Prefer a fixed lane to a new bundle ID, because each new bundle ID asks for the macOS permissions again. Dev builds sign local-only by default. Leave `--cloud-entitlements` off, because iCloud sync stays off on this Mac. Do not delete a dev support folder or reset its permissions unless the operator asks.

---

## 4. RESOLVING A REPIN CONFLICT

A conflict stops the run before this repo changes. `repin` names the conflicting files and prints the commands that save a resolved patch. It exits 1. The rehearsal tree stays on disk under `~/Library/Caches/muesli-fork/`, so the conflict markers are still there to open.

Fix the conflict markers in the files it named, save the patch with the command it printed, then rerun the same repin. The two printed commands look like this, with the paths filled in for a run to `v0.8.4`:

```bash
git -C "$HOME/Library/Caches/muesli-fork/repin-v0.8.4/src" add -A && git -C "$HOME/Library/Caches/muesli-fork/repin-v0.8.4/src" diff --cached --full-index HEAD > "muesli-app/fork/patches/0001-auto-record-detected-meetings.patch"
bash scripts/fork.sh repin v0.8.4
```

The first command stages the resolved files and writes the patch from the cache. The patch path it prints is the file in `muesli-app/fork/patches/`, so the saved patch is the one the rerun reads. Each patch that applies is committed during the rehearsal, so the diff against `HEAD` holds the resolved change alone.

The rerun starts from a clean clone of the target tag and applies the saved patch, which is why a saved patch may sit in the working tree. Nothing in this repo changes while the rehearsal fails, so the pin stays where it was.

On success the pin moves to the target commit, `muesli-app/` is rebuilt from it and the refreshed patches replace the ones in `fork/patches/`. The run then ends with the next steps it expects: build, then install with Muesli closed, then commit `muesli-app/`.

---

## 5. VALIDATION

```bash
bash -n scripts/fork.sh && shellcheck scripts/fork.sh
```

Expected output: none. Both checks pass on the script.

```bash
python3 -c "import json; json.load(open('muesli-app/fork/UPSTREAM.json')); json.load(open('muesli-app/fork/settings.json')); print('ok')"
```

Expected output: `ok`. Both pin files parse as JSON.

Two further checks need no installed app. `status` reads the pin, the newest release tag and the installed app. It exits 0. A rehearsal against an older tag in a copy of this repo reaches the conflict path and leaves this repo untouched.

---

## 6. UPKEEP

When upstream ships a release, run `repin latest`, then `build`, then quit Muesli and `install`, then commit. Start with `muesli-app/` committed, because `repin` refuses on uncommitted changes there.

Upstream tracks a few files that this repo's ignore rules skip, today `scripts/dev-test.sh`. A plain `git add` leaves them out. `repin` prints the ones it finds, so stage those with `git add -f`.

When upstream adds a file this repo should not carry, add its path to the remove list and repin. A path dropped by hand comes back on the next repin.

If upstream ships the auto-record setting itself (upstream issue 801), go back to the signed upstream app. Patch 0002 only fixes a link in upstream's README, which is no reason to keep a fork. Patches 0003 and later need their own decision in that case.

Keep `muesli-app/LICENSE` and `muesli-app/NOTICE` in place. They carry upstream's MIT terms and the Apache-2.0 notice for the vendored FluidAudio code.

---

## 7. RELATED

| Resource | What it is |
| --- | --- |
| [`../../scripts/fork.sh`](../../scripts/fork.sh) | The script behind all four commands, with its usage header and exit codes |
| [`../../scripts/README.md`](../../scripts/README.md) | The other scripts in this system |
| [`../../references/system-map.md`](../../references/system-map.md) | Where the fork sits in the system |
| [`../../references/cli-capabilities.md`](../../references/cli-capabilities.md) | The `muesli-cli` contract, which replaces upstream's agent skill |
| [`../../SKILL.md`](../../SKILL.md) | When a session repins, builds or installs |
| [`../LICENSE`](../LICENSE) | Upstream's MIT license |
| [`../NOTICE`](../NOTICE) | The Apache-2.0 notice for the vendored FluidAudio code |
| [Muesli upstream](https://github.com/Muesli-HQ/muesli) | The source this fork pins |
