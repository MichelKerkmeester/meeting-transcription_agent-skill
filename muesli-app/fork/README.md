---
title: "Muesli Fork: Source Tree, Upstream Base and Fork Features"
description: "The source tree of the fork, the upstream base it takes releases from, and the commands that build and install it."
trigger_phrases:
  - "muesli fork readme"
  - "muesli-app source pin"
  - "muesli upstream release"
  - "muesli fork features"
---

# Fork

> The source tree of `muesli-app/`, the upstream base it takes releases from, and the commands that build and install it.

## 1. OVERVIEW

`muesli-app/` is the source of the fork and is edited directly. Every change is a commit on `main`. `muesli-app/fork/UPSTREAM.json` names the upstream release the tree last took in, today `v0.8.6` at commit `ecc2af265409168ea52c1eb10cc46403cd7212f6`, taken in on 2026-12-04, and that commit is the base of every later three-way merge. Nothing regenerates the tree.

The patch files lived in `muesli-app/fork/patches/` until commit `c5f9dd3a445c022dee38649e7e7ab648b611831b`, the last one that holds them, and `git show c5f9dd3a445c022dee38649e7e7ab648b611831b:muesli-app/fork/patches/<number>-<name>.patch` prints any of them. They are the record of the feature changes made before the switch. Nothing applies them and nobody edits them.

`muesli-app/fork/` is the fork layer. Upstream ships no `fork/` folder. It holds the upstream base, the list of fork features, the list of upstream paths this repo does not carry and the conversion tools. The fork's own source files sit in the tree beside upstream's, and `conversion/fork-delta.txt` lists them as `only-new`.

The tree carries no upstream history, because it was exported with `git archive` at the pinned tag.

Upstream's `CLAUDE.md` and its `skills/` folder are not kept. `CLAUDE.md` repeats `AGENTS.md`, which stays, and the two skills under `skills/` are covered by this system's skill: the CLI contract lives in [`../../references/cli-capabilities.md`](../../references/cli-capabilities.md), and the build rules live in this file. The tree carries neither path, and an upstream merge skips both.

Upstream ships under the MIT license, with an Apache-2.0 notice for the vendored FluidAudio code. Both files stay in `muesli-app/`.

At commit `c5f9dd3a445c022dee38649e7e7ab648b611831b` the tree equalled upstream `v0.8.6` plus the 16 patch files, minus the remove list. Upstream at `v0.8.6` carries no `.gitattributes` and no symlinks.

---

## 2. KEY FILES

| File | What it holds |
| --- | --- |
| [`UPSTREAM.json`](./UPSTREAM.json) | The upstream base: `repository`, `tag`, `commit` and `pinned_on` name the release the tree last took in, today `v0.8.6` at commit `ecc2af265409168ea52c1eb10cc46403cd7212f6`, taken in on 2026-12-04. That commit is the base of every later three-way merge. `model` is `source-tree`, and `source_since` is 2026-12-06, the date the tree became the source. `last_generated_commit` is the last commit of this repository whose tree was generated from the tag and the patches, and `patches_last_commit` is the last commit that holds the patch files, today `c5f9dd3a445c022dee38649e7e7ab648b611831b`. The `remove` list names the upstream paths the tree does not carry: upstream's agent and CI files, its CI scripts, `CLAUDE.md` and `skills`. A path in that list must be relative, carry no `..` and sit outside `fork/`. |
| [`features.tsv`](./features.tsv) | One row per fork feature, tab separated: `name`, `number` and `kind`. `number` is the four digit number the feature had as a patch file, kept as a historical id. `kind` is `feature`, `docs` or `tests`. A change that lands after the switch adds its own row with `-` as number. |
| [`markers.json`](./markers.json) | It maps a fork feature name from `features.tsv` to one string literal of 16 bytes or more that only that feature adds. The build check fails when a marker is in no file of `Contents/MacOS/` of the staged app, which proves each fork feature is still in the binary. That proof matters most after an upstream merge. The check fails too when the file cannot be read, holds no entry or holds a marker under 16 bytes. A feature with no entry is skipped. Today thirteen features have an entry, and six have none: `auto-record-detected-meetings` is proven by the settings check instead, `drop-link-to-removed-agent-skill` changes a document only, `late-calendar-auto-record` adds constants and no literal, `matcher-corpus-tests` and `meeting-vocabulary-corpus-tests` add test files only, and `local-build-settings` changes build settings and adds no literal. |
| [`settings.json`](./settings.json) | The settings the fork needs in Muesli's config, today `{"auto_record_detected_meeting_platforms": ["slack"]}`. `install` adds a key only when the config does not set it yet, and `build` and `install` check that the binary knows every key. |
| [`code-conventions.md`](./code-conventions.md) | The code conventions of the fork: the header, the comment rules, the section dividers, the kebab-case rule for Swift file names with its eight brand words and the same rule for the folders under `native/`. A worker that converts a file reads this document and nothing else. |
| [`conversion/`](./conversion/) | The tools of the code convention conversion. `logic_diff.py` proves that a change touches comments and whitespace only. `convention_check.py` counts what is left to convert, `apply_mechanical.py` makes the edits that need no judgement, `plan_slices.py` cuts a file list into slices and `kebab_names.py` holds the file name rule. `upstream_merge.py` merges an upstream release into the tree for `repin`. `exclusions.txt` lists the paths no conversion edits. `fork-delta.txt` lists the code files whose logic differs from the upstream base, one upstream path per line, with `only-new` for a file the fork added, under the name it has in the tree, and `only-old` for a code file upstream ships, the tree does not carry and the `remove` list does not name, today none. It says what the fork changes, which the patches said before. `renames.json` maps an upstream path to its path in the tree. It holds 857 entries: the 712 renamed Swift files, which are all but `main.swift` and the two `Package.swift` files, 109 more files under `native/` that moved with their folder and kept their name, and the 36 renamed folders. Every tracked upstream file under `native/` has an entry. See [`conversion/README.md`](./conversion/README.md). |

### Fork features

The 19 fork features of this tree.

| Feature | Number | Kind | What it does |
| --- | --- | --- | --- |
| `auto-record-detected-meetings` | `0001` | `feature` | The behavior change. A detected meeting starts recording at once on the platforms the config lists, instead of waiting for a click on the detection prompt. It touches `models.swift`, `muesli-controller.swift` and `models-tests.swift`. |
| `drop-link-to-removed-agent-skill` | `0002` | `docs` | Drops the sentence in upstream's `README.md` that links to `skills/muesli-agent/SKILL.md`, because the tree does not carry that skill. It touches `README.md` only. |
| `harden-meeting-hook-runner` | `0003` | `feature` | Hardens the meeting hook runner. The log line reports the exit status the process reports, the hook log rotates past 1 MiB into `meeting-hook.log.1`, and the payload gains the optional keys `title`, `startedAt`, `durationSeconds` and `source`. On a timeout the runner signals the hook's whole process group, first SIGTERM and then SIGKILL, when the hook leads that group, so a child that ignores SIGTERM does not survive. A hook that leaves its group keeps running. The stderr read is bounded to 1 second, so a child that the hook leaves behind loses stderr 1 second after the hook ends, and the outcome line no longer waits for it. The payload is written off the calling thread, so a hook that never reads its input still times out and one that closes it early still logs its exit status. It touches `meeting-hook-runner.swift`, `muesli-controller.swift` and the two hook test files. |
| `dictionary-threshold-and-import-diagnostics` | `0004` | `feature` | Makes the dictionary threshold control honest and the import readable. The slider, the text field and the model share one range of 70 to 95 percent, `CustomWord.thresholdRange`, and the slider end label reads 95%. An import says how many thresholds it adjusted to that range, and a file that cannot be read names the cause: not JSON, the wrong shape, or an entry number with a missing or invalid field. An import that cannot be saved says `Could not save the imported dictionary to config.json. The entries stay active until Muesli quits.` An imported entry with no replacement keeps the replacement the dictionary already holds, and an empty string still clears it. It touches `custom-word-matcher.swift`, `custom-word-dictionary.swift`, `dictionary-view.swift`, `dictionary-file-operations.swift` and three test files. |
| `global-search-terms-and-cli-search` | `0005` | `feature` | Makes a multi-word global search match every document that holds all its words in any position, and adds the read-only command `muesli-cli meetings search`. Each word is quoted and required, a part in double quotes stays one phrase and operator characters read as plain words. The command opens the database read-only, installs no schema and reports a missing index with a fix. `muesli-cli meetings search` with a `--db` path that has no file fails with `database_unavailable`, the message `No Muesli database exists at <path>.` and the fix `Check the --db path, or open Muesli once so it creates the library.` instead of printing an empty result. The chat history lookup keeps its literal phrase. It touches `global-search-index.swift`, `global-search-service.swift`, `muesli-cli.swift`, two search test files and the new `fork-query-plan-tests.swift`. |
| `template-transfer-and-snapshot-fallback` | `0006` | `feature` | Lets the templates manager export custom meeting templates to a JSON file and import them back. The file is an array of name, prompt and icon with no ids, and an import also reads an app config file. An import adds new names, updates a changed prompt or icon in place and skips identical or empty entries, then states the counts. The import message names the templates whose prompt or icon it replaced, as ` Replaced the prompt or icon of: <names>.` with at most five names and then ` and <N> more`. A second import while one runs is refused and returns no message. An import that cannot be saved says `Could not save the imported templates to config.json. They stay active until Muesli quits.` A re-summarize now keeps a stored template prompt when the stored name is missing. It touches `meeting-templates.swift`, `meeting-templates-manager-view.swift`, one test file and adds `custom-meeting-template-codec.swift`, `meeting-template-file-operations.swift` and two test files. |
| `late-calendar-auto-record` | `0007` | `feature` | Lets calendar auto-record act on an event that started up to ten minutes ago, instead of only within 90 seconds. The wider window applies to calendar auto-record only and never reaches past the event's end. The start prompt and the recording conflict notice keep the 90 second window. The set of handled events lives in memory, so a relaunch inside the ten minutes can record the same meeting again. The feature was renamed from its older Chime name because the Chime detection half was dropped, and it holds no Chime code. It touches `scheduled-meeting-notification-policy.swift`, `muesli-controller.swift` and `meeting-notification-controller-tests.swift`. |
| `summary-output-language-and-length-guard` | `0008` | `feature` | Adds two config keys for meeting summaries, set in `config.json` with Muesli closed. `meeting_summary_output_language` is empty by default. When set, it ends the summary system prompt with `Write the notes in <language>.`, with the value trimmed and cut to 40 characters. `meeting_summary_max_transcript_characters` is 0 by default, which means no cap. A positive value sends only the first 60 percent and the last 40 percent of that many characters, with the line `[... N characters omitted ...]` between them and one stderr line that states N. A cap under 200 counts as 200. The cap counts its marker inside the cap, so a cap of 1,000 on a longer transcript sends 579 leading and 386 trailing characters around a marker that names the characters not sent, 1,000 characters in all. A summary made from a capped transcript ends with the line `> Summary made from a capped transcript: N characters were not sent to the model.` With both keys at their defaults the prompts do not change. The keys have no settings screen and no entry in `settings.json`, and `muesli-cli transcribe --summarize` does not read them. It touches `meeting-summary-client.swift`, `models.swift`, `meeting-summary-client-tests.swift` and `models-tests.swift`. |
| `auto-export-overwrite-and-log-rotation` | `0009` | `feature` | Makes a repeated export of the same meeting replace its earlier export file instead of adding a numbered copy, and rotates the export log. It diverges from upstream on purpose. Upstream appends a numeric suffix to a repeated export, and this fork replaces the earlier file of the same meeting, because the operator resumes finished meetings. A small index, `meeting-markdown-export-index.json` in the support folder, maps each meeting id and format to the path last written, the kind of content (notes, transcript or full meeting) and the size and modification time of the file as written. It holds no title and no meeting text. An entry from an older index has no kind, so it is never replaced. A file is replaced only when the entry's kind equals the kind of the new export, the file is a regular file in the current export folder and it still has the recorded size and modification time. The check runs again right before the swap. In every other case the file is written under the old no-overwrite rule, so a copy the operator moved, edited or replaced is never touched, a symbolic link is never written through and another meeting's file is never replaced. A replacement that fails is logged with the old and the new path, the index keeps the old entry and the export goes to a new numbered file. The log names each replaced path. A PDF renders to a hidden temporary file in the export folder and moves into place, so it is never read into memory. The bytes of a first export do not change, and `meeting-exporter.swift` is not touched. `meeting-markdown-export.log` moves to `meeting-markdown-export.log.1` once it passes 1 MiB. The new generation is staged under a temporary name first, so a rotation that fails keeps the older generation and the log and writes one line saying so. Known limits: a tool that edits a file in place and then restores its size and modification time goes unseen. A Markdown replace needs the system replacement folder on the export volume, so on a network or external volume without one the replace fails, is logged and the export goes to a numbered copy. The few microseconds between the last check and the swap stay open. The feature rewrites the upstream tests `collisionAppendsSuffix` and `concurrentExportsReserveDistinctDestinations` on purpose, so an upstream merge conflicts there when upstream edits them. Keep the fork's version of both then. It touches `meeting-markdown-auto-exporter.swift` and `meeting-markdown-auto-exporter-tests.swift`. |
| `system-diarization-failure-signal` | `0010` | `feature` | Makes a silent failure visible. When system audio speaker labeling fails, the app used to drop the error and label every remote line Others with no trace of why. The feature catches the error, writes one stderr line that starts `[meeting] system diarization failed:` and appends one line with the time and the privacy-safe reason to `meeting-diarization-failures.log` in the Muesli support folder. The log is written whether or not the `MeetingDiagnostics.enabled` flag file exists. No transcript label changes, a failed log write never fails the meeting and the log has no rotation because a failure is rare and a line is about 150 bytes. The catch follows upstream's microphone branch in `meeting-session.swift` (Muesli-HQ/muesli PR #636, commits `4070432da3` and `8206adba74`) and the append follows upstream's `MeetingHookRunner.writeLog` (PR #67, commit `50a4963120`), both under upstream's MIT license. Upstream PR #648 replaces the lines this feature changes, so drop this feature at the first upstream merge after it lands. It touches `meeting-session.swift` and `meeting-session-diagnostics-tests.swift` and adds `system-diarization-failure-log.swift`. |
| `defer-forced-chunk-rotation-to-speech-end` | `0011` | `feature` | Stops the forced audio chunk cut from splitting a word. The VAD controller cut a chunk at 5 seconds whatever was being said, so half a word went to one transcription call and half to the next. The cut now waits for the next end of speech when speech is active at the maximum, and happens at once during silence, as before. A cut that waits is forced 3 seconds later, so a chunk is at most 8 seconds long. The controller tracks speech from the VAD start and end events, and stopping or starting clears a waiting cut, and so does `notifyRotation`, which nothing calls yet. The live transcript can lag up to 3 seconds more than before. It touches `streaming-vad-controller.swift` and `streaming-vad-controller-tests.swift`. |
| `meeting-chat-excerpt-cap-and-stop-words` | `0012` | `feature` | Filters meeting chat question words by the question's own language. Chat dropped 28 English function words from a question and kept every function word of any other language, so a Dutch question matched almost every passage. The question language is now detected on the question alone. At a confidence of 0.6 or more, the matching list of the Insights stop-word table is added to the English words. An English or unsure question gets exactly the tokens it got before, and the English list of that table is never added. The table gains a Dutch list, which the Insights word cloud and the `stop_words` table of the chat history SQL use too, and each of the question and its two prior questions is detected and filtered on its own. The name still says excerpt cap, but the cap half was dropped and the 12,000 byte limit and the chat client are untouched. It touches `meeting-chat-retrieval.swift`, `insights-word-analyzer.swift` and their tests. |
| `meeting-custom-words` | `0013` | `feature` | Applies the personal dictionary to meeting transcripts and live captions. Until now the dictionary only worked in dictation, because both meeting functions skip it on purpose and nothing ran it on a meeting. The saved transcript of a live meeting, a re-transcription and an audio import now pass through the dictionary once, line by line, after stitching and speaker formatting. A line keeps its timestamp, its speaker label and its line break, and only the text after the label is replaced. Committed live caption lines show the replaced text, while the stored checkpoints and the partial lines keep the engine's text. A Whisper meeting model also gets a vocabulary prompt of whole dictionary terms within 32 tokens, bound to meeting decodes only, so dictation carries none. The budget follows `WhisperVocabularyPrompt.swift` of Meeting Transcriber, `github.com/pasrom/meeting-transcriber`, under its MIT licence, `Copyright (c) 2025 pasrom`. Parakeet vocabulary boosting is not built and the feature adds no model download. It adds `meeting-vocabulary.swift` and its test file `meeting-vocabulary-tests.swift` and touches `meeting-session.swift`, `muesli-controller.swift`, `audio-file-import-controller.swift`, `transcription-runtime.swift` and `whisper-cpp-backend.swift`. |
| `dictionary-sort-filter-tags` | `0014` | `feature` | Makes the Dictionary screen browsable. The screen gains a search box, a sort menu, filters for replacement, threshold and tag, a word count and tags shown as chips, plus selection of the shown words, a bulk delete that asks for confirmation, a bulk add of one tag and an empty state with a Clear filters button. A dictionary entry may now carry two optional fields, `added_at` and `tags`. Word matching is unchanged. Upstream Muesli and a build without this feature read such an entry and write it back without the two fields. It adds `custom-word-metadata.swift`, `dictionary-browser.swift` and `dictionary-browser-views.swift` plus the test files `custom-word-metadata-tests.swift` and `dictionary-browser-tests.swift`, and touches `custom-word-matcher.swift`, `custom-word-dictionary.swift`, `dictionary-view.swift` and `muesli-controller.swift`. |
| `matcher-corpus-tests` | `0015` | `tests` | Adds the matcher corpus, a table of text rows run through `CustomWordMatcher.apply`. Each row carries a baseline string, which is what the matcher returns today defects included, and a desired string. The suite asserts the baseline and reports precision, recall and F1 per class against the desired string, so each later matcher fix moves rows from baseline to desired. It adds the test file `custom-word-corpus-tests.swift` and nothing else, so the app binary is unchanged. |
| `meeting-vocabulary-corpus-tests` | `0016` | `tests` | Adds the meeting layer corpus, cases through `MeetingVocabulary.apply` and `liveLine` for speaker prefixes, line breaks, deletes, doubled output and segments split across two captions. Pairs of segments run both ways, each alone as the captions do and joined by `TranscriptFormatter.merge` as the saved text does. The suite asserts the baseline and reports a second pass number per case. It adds the test file `meeting-vocabulary-corpus-tests.swift` and nothing else, so the app binary is unchanged. |
| `speaker-identification` | `0017` | `feature` | Recognises people by voice across meetings. After a meeting or an import, the diarization session keeps one voice print per speaker, stores it in local tables through `DictationStore` and matches it against the voices of people the user confirmed. A pure matcher applies a suggest floor, an automatic floor and a margin over the next person, and gives one person to one speaker per meeting. A user choice is locked and a rejection is remembered. Only a name the user confirmed teaches. Voice memory, automatic naming and live names start on and each has a switch in Settings. The thresholds are config fields with unmeasured placeholder values. The saved transcript keeps its speaker labels. Voice prints never leave the store: not in iCloud sync, exports, CLI output, telemetry or prompts. It adds `speaker-voiceprint-matcher.swift`, `speaker-identity-store.swift`, `speaker-print-accumulator.swift` and `speaker-identity-capture.swift` with their tests, and touches `dictation-store.swift`, `meeting-recording-transcriber.swift`, `transcription-runtime.swift`, `transcript-formatter.swift`, `meeting-session.swift`, `muesli-controller.swift`, `audio-file-import-controller.swift`, `models.swift`, `muesli-settings-definitions.swift` and `settings-view.swift`. Names resolve at read time: the meeting view, Markdown and PDF export, `muesli-cli meetings get` and the transcript sent to a regenerated summary show the applied name over its label, and a rename or an undo changes every surface at once. The meeting view adds a label menu to name, confirm or reject a speaker, and suggestion chips. A backfill review proposes names for older meetings with one undo per batch. Phase two adds `speaker-name-layer.swift`, `speaker-assignment-service.swift`, `speaker-backfill-alignment.swift`, `speaker-backfill-service.swift`, `speaker-backfill-review-view.swift`, `speaker-sample-player.swift`, `speaker-threshold-calibration.swift`, `speaker-name-summary-input.swift` and `meeting-speaker-assignment-view.swift` with their tests, and touches `meeting-detail-view.swift`, `meeting-exporter.swift`, `meeting-markdown-auto-exporter.swift` and `muesli-cli.swift`. Phase three adds live provisional names: each system audio chunk is embedded once after its transcription, chunks are grouped into voices of the meeting and matched against known people, and the name shows beside the line as provisional. It lives in memory only, the saved transcript and its checkpoints keep `Others`, and the pass at stop replaces it. A chunk purity count against the final diarization is logged at stop. It adds `live-speaker-grouper.swift`, `system-chunk-purity.swift` and `live-speaker-naming.swift` with their tests, and touches `transcription-runtime.swift`, `meeting-session.swift`, `muesli-controller.swift` and `live-transcript-view.swift`. |
| `people-page` | `0018` | `feature` | Adds People as its own sidebar destination. It lists the people with stored voices and the voices not yet named, plays and deletes single samples, forgets one voice or all voices after a confirmation, and starts the backfill review. Its header carries the same three switches as Settings: voice memory, automatic naming and live names. A calibration readout scores the confirmed samples against the current thresholds. An old saved sidebar order gains People at its end. It adds `people-view.swift`, `people-view-model.swift` and `person-voice-detail-view.swift` with their tests, and touches `app-state.swift`, `sidebar-order.swift`, `dashboard-root-view.swift` and `window-appearance-tests.swift`. |
| `local-build-settings` | `-` | `feature` | The settings `scripts/fork.sh build` passes to upstream's build script, which change what the built app does without a source change. An empty `MUESLI_SPARKLE_FEED_URL` writes an empty `SUFeedURL`, so the app creates no Sparkle updater and no upstream release replaces the fork. `MuesliLocalOnly.entitlements` sign the app without the two iCloud keys, so iCloud sync and the phone bridge stay off. `MUESLI_USE_XCODE_BUILD=1` builds the app through xcodebuild, with DerivedData in `~/Library/Caches/muesli-fork/xcodebuild/release`, so the app carries `Contents/Resources/Metadata.appintents`, the file the build script names as what lets the Shortcuts app, Siri and Spotlight find the app's actions. This needs `xcodegen` and full Xcode. `XCODE_XCCONFIG_FILE` names a settings file that `build` writes, which leaves out two kinds of file. The two READMEs of the app shell folder would both be copied to `Resources/README.md` and fail the build. The MLX `.metal` shaders need the Metal Toolchain, which Xcode does not include. `build` always leaves them out, also on a Mac that has the toolchain, so the app carries no MLX shader library, as a SwiftPM build carries none. After the build, `build` unregisters Xcode's throwaway app from Launch Services. The build check proves the empty feed and the metadata with its six actions. It touches no file under `native/`. |

### Change phases

Each later phase adds its row.

| Phase | What changed | Proof |
| --- | --- | --- |
| 014 | The tree became the source of the fork. The patch folder was deleted, `repin` refuses, `features.tsv` lists the fork features and `markers.json` is keyed by feature name. | A fresh clone of `v0.8.6` with all 16 patch files applied and the remove list dropped equalled the tree with 0 differing files, at commit `c5f9dd3a445c022dee38649e7e7ab648b611831b`. `fork-delta.txt` holds 54 lines. |
| 015 file-names | Every Swift file but `main.swift` and the two `Package.swift` files got a kebab-case name, 712 files, and every reference to a file by name follows. Folders, types and modules keep their names. The change is two commits. The first only moves the files. The gate fails on it alone, because the tests that read source files still name them by the old names, so a bisect skips it. The second updates the references, `renames.json`, `exclusions.txt`, `fork-delta.txt` and the gate list. The old name of `llm.swift` is also the name of an outside library, and every mention that means the library stays. | Git records each of the 712 moves as a rename with identical content. `logic_diff.py` with the rename map lists one code file, `fork-query-plan-tests.swift`, where a file name built from two parts changed. The gate still runs 906 tests in 43 suites. |
| 016 core-cli-scripts | The 170 code files of the core library, the CLI, the app shell, the icon library, the C and Objective-C bridges and the build scripts follow the code conventions. Each file has its header. Comment sentences start with a capital and 21 trailing comments sit on the line before their code. The 28 Swift files and the 10 shell scripts of 200 lines or more carry numbered section dividers around the order they already had. The change is comments and blank lines only: 889 lines added and 30 removed. | `logic_diff.py` prints `logic_changes=0 files_checked=170` for the change and `convention_check.py` prints `violations=0` for the 170 files. Every line that holds a license or provenance word is byte-identical. `fork-delta.txt` still matches with 54 lines. The gate runs 906 tests in 43 suites with the same test names as before. |
| 017 app-sources-a-l | The 148 files of the app target whose names start with a to l follow the code conventions. Each file has its header. Comment sentences start with a capital and 41 trailing comments sit on the line before their code. The 84 files of 200 lines or more carry numbered section dividers around the order they already had. Three comments lost an upstream issue number and kept their reason. The change is comments and blank lines only: 1,069 lines added and 123 removed. | `logic_diff.py` prints `logic_changes=0 files_checked=148` for the change and `convention_check.py` prints `violations=0` for the 148 files. Every line that holds a license or provenance word is byte-identical. `fork-delta.txt` still matches with 54 lines. The gate runs 906 tests in 43 suites with the same test names as before. |
| 018 app-sources-m | The 106 files of the app target whose names start with m follow the code conventions. Each file has its header. Three comment sentences got a capital and 12 trailing comments sit on the line before their code. The 50 files of 200 lines or more carry numbered section dividers around the order they already had. Three comments lost an upstream issue number and kept their reason. The change is comments and blank lines only: 720 lines added and 67 removed. | `logic_diff.py` prints `logic_changes=0 files_checked=106` for the change and `convention_check.py` prints `violations=0` for the 106 files. Every line that holds a license or provenance word is byte-identical. `fork-delta.txt` still matches with 54 lines. The gate runs 906 tests in 43 suites with the same test names as before. |
| 019 app-sources-n-w | The 108 files of the app target whose names start with n to w follow the code conventions. Each file has its header. Seven comment sentences got a capital and 28 trailing comments sit on the line before their code. The 42 files of 200 lines or more carry numbered section dividers around the order they already had. Two comments lost an upstream issue number and kept their reason. The change is comments and blank lines only: 592 lines added and 100 removed. | `logic_diff.py` prints `logic_changes=0 files_checked=108` for the change and `convention_check.py` prints `violations=0` for the 108 files. Every line that holds a license or provenance word is byte-identical. `fork-delta.txt` still matches with 68 lines. The gate runs 906 tests in 43 suites with the same test names as before. |
| 020 test-sources | The 247 files of the test targets follow the code conventions in the light form for tests. Each file has its header. 77 comment sentences got a capital and 234 trailing comments sit on the line before their code. A test source takes no section dividers, so no `// MARK:` line was added, numbered or capitalized. Four comments lost an upstream issue number and kept their reason, one of them a `// MARK:` label, two history phrases stand in the present tense and three comments that repeat the code are gone. Test names, display strings and fixture strings are unchanged. The change is comments and blank lines only: 1,217 lines added and 245 removed. | `logic_diff.py` prints `logic_changes=0 files_checked=247` for the change and `convention_check.py` prints `violations=0` for the 247 files and for the whole app. No removed or changed line holds a license or provenance word. `fork-delta.txt` still matches with 68 lines. The gate runs 906 tests in 43 suites with the same test names as before. |
| 028 native-folder-names | The 36 folders under `native/` whose names held a capital letter have kebab-case names: `native/MuesliNative` is `native/muesli-native`, `Sources` is `sources` and `MuesliCore` is `muesli-core`. The 815 tracked files under `native/` moved with their folders. Swift module, target, product and package names stay, and so does every file name. Every SwiftPM target names its folder with `path:`, and the product line names the UI package by its folder, `package: "ai-elements-swift"`. Every reference to a native path follows, in 63 files: the two manifests, `project.yml`, four app sources, six test files, the build scripts, the documents and `scripts/fork.sh`. Six renamed folders ship inside resource bundles: `med-asr`, `skills`, `fonts`, the two `licenses` folders and the `resources` folder of the UI package. The four lookups by folder name follow. In the ten license and notice lines that name a renamed folder only the folder path changed, and no license file changed. The change is two commits. The first only moves the files. It does not build alone, because the manifests still name the old folders, so a bisect skips it. The second updates the references, `renames.json`, `fork-delta.txt` and `kebab_names.py` with two tests. | Git records each of the 815 moves as a rename with identical content. A script rebuilds each of the 63 rewritten files from its old version by the path rule and a hand list of 29 rows, and each equals the file as the path pass left it. This README and `code-conventions.md` got hand-written text for this phase after that pass. `logic_diff.py` with the move map prints `logic_changes=0 files_checked=815` for the moves. For the second commit it lists three code files: `kebab_names.py`, its test and the manifest of the UI package, which gained two `path:` arguments. `fork-delta.txt` holds 69 lines, one more, for that manifest. `convention_check.py` prints `violations=0` for the whole app. The gate runs 906 tests in 43 suites with the same test names as before. `xcodegen generate` did not run, because `xcodegen` is not installed on the build Mac. |
| 021 readmes-architecture | Each of the 19 folders that hold source code and had no README has one, and `ARCHITECTURE.md` at the root of `muesli-app/` describes the two Swift packages, their targets and dependencies, the dictation flow, the meeting flow and the build. A README states what the files of its folder show: the role of the folder, its files and its entry points. Each SwiftPM target whose folder gained a README excludes it from the target: 11 targets gained an `exclude` argument, 9 in `native/muesli-native` and 2 in `native/ai-elements-swift`, and the arguments name 13 README files. No source file changed, and the three READMEs upstream ships stay as they are. | Each manifest equals its old text once the README `exclude` arguments are taken out. `logic_diff.py` lists the two manifests and no other code file, and `convention_check.py` prints `violations=0` for the whole app. `fork-delta.txt` gained one line, the manifest of `native/muesli-native`, and holds 70 lines. The gate runs 906 tests in 43 suites with the same test names as before. SwiftPM prints 2 unhandled-file warnings, as before, and neither names a new README. |
| 022 feature-catalog | `feature-catalog/` at the root of `muesli-app/` lists what the app does: 229 entries at this phase and 241 since the speaker identification and People page entries, in 16 category folders and a root file with one section per entry. An entry states the behavior the code shows, lists its source and test files and names at least one line and symbol as an anchor. Its origin line marks the feature as upstream's, as added by a fork feature or as changed by one, and the last section of the root file links the entries of the fork, 38 after the later reads: 11 added and 27 changed, and 65 since the speaker features: 23 added and 42 changed. `fork/conversion/check_catalog_anchors.py` is new, with its tests. It checks every path in the implementation table and the test table of an entry, every line and symbol anchor, the origin line and the link from the root file. No source file of the app changed. | The checker prints `entries=229 anchors=510 violations=0` with the feature list, so an origin line names each of the 13 fork features of kind `feature`. The package validator for feature catalogs prints `PASS: 0 violations`. Each entry was written from the code by one worker and read against the code by a second one, and each sentence the second one doubted was checked in the code before it was corrected. `logic_diff.py` prints `delta=same files=70`, and `convention_check.py` prints `violations=0` for the whole app. The tool tests run 266 tests. The gate runs 906 tests in 43 suites with the same test names as before. |
| 023 manual-testing-playbook | `manual-testing-playbook/` at the root of `muesli-app/` holds one scenario for each catalog entry, 229 at this phase and 241 since the speaker identification and People page scenarios, in the same 16 category folders, and a root file with the run rules, invented fixtures and an index. A scenario states what it needs, its preconditions, the steps, the expected signals, when it passes, when it fails and how to undo it. Steps use the app or one `muesli-cli` command and change only fixture data. `fork/conversion/check_playbook_scenarios.py` is new, with its tests. It checks that every catalog entry has a scenario, the links, the sections and fields, the needs values, the ids, an undo line and that no step names the database or the settings file. No source file of the app changed. No scenario has been run in the installed app yet. | The checker prints `scenarios=229 entries=229 violations=0`. The package validator for playbooks prints `PASS` with `violations=0`. Each scenario was written by one worker from its catalog entry and read against the code by a second one, and the doubted sentences were checked in the code before they were corrected. `logic_diff.py` prints `delta=same files=71`, and `convention_check.py` prints `violations=0` for the whole app. The tool tests run 289 tests. The gate runs 906 tests in 43 suites with the same test names as before. |
| 025 upstream-update | `fork.sh repin [latest\|<tag>] [--no-test] [--resume]` merges an upstream release into the tree in a rehearsal outside the repository and swaps the tree in only when it is clean. `fork/conversion/upstream_merge.py` is new, with its tests: it handles changed, added, deleted, renamed, skipped and binary files and checks, file by file, that no upstream change was lost. `swap_tree` is back. `status` exits 0 when upstream cannot be reached. `logic_diff.py` in folder mode reads the remove list from `fork/UPSTREAM.json`, so `fork-delta.txt` lost its 15 `only-old` lines and holds 56. It also builds its rename matcher once per map, so the comparison takes seconds instead of minutes. No file of the app changed and no release was taken in. | The tool and its tests were written by different models from one written contract. The tool tests run 318 tests. A throwaway script drove `repin` against a synthetic upstream through clean, conflicted, resumed and failed runs. A trial run of `v0.8.5` in a scratch clone merged 182 files clean, reported 104 conflicts and changed nothing. After a crude resolution that took upstream's side, `--resume` ran every later step through the swap in that clone, and no file outside the conflicts failed the check. `logic_diff.py` prints `delta=same files=56`. The gate runs 906 tests in 43 suites with the same test names. |
| 029 app-intents-build | `fork.sh build` builds the app through xcodebuild, so the staged app carries `Metadata.appintents` and the Shortcuts app can find the six muesli actions. The build fails when that file is missing or lacks one of them. It leaves out the app shell READMEs and the MLX `.metal` files and unregisters Xcode's throwaway app. The two frameworks moved from `Contents/MacOS` to `Contents/Frameworks`. No file of the app changed. | The extracted metadata keys the six actions by type name. The new check failed on six doctored copies and on a signed bundle without the file, each with its own message. The signature and the entitlements equal those of the build before, `muesli-cli --help` prints the same text from both bundles and no linked library lost its path. Build times on one Mac: 16 seconds warm before, 688 seconds for the first Xcode build and 19 seconds warm after. A build after a source change compiles the app twice, once for the app and once for `muesli-cli`: after one changed file it took 329 seconds, against 144 before. |
| 026 conversion-install | The converted tree was compared with the last generated tree in one pass, and an update to upstream `main` was drilled in a scratch copy. Section 4 holds the measured cost. No file of the app changed and no release was taken in. | The comparison finds logic changes only where a later change made them on purpose: folder paths and README `exclude` entries in the two manifests, one built file name in a test, and the one test fixed for gate stability. `logic_diff.py` prints `delta=same files=56` and `convention_check.py` prints `violations=0` for the whole app. The catalog and playbook checkers print `violations=0`. |

---

## 3. ENTRYPOINTS

Run every command from the system folder. All four live in one script.

```bash
bash scripts/fork.sh status
bash scripts/fork.sh repin latest
bash scripts/fork.sh build
bash scripts/fork.sh install
```

**`status`** reads the base, the newest upstream release tag and the installed app. It writes nothing. It exits 0, also when upstream's tags cannot be listed, for example offline. The second line then reads `upstream  unknown: could not list release tags (offline?)`. It exits 1 when `markers.json` cannot be read. On this repo it prints:

```text
base      v0.8.6 (ecc2af265409), tree is the source, 11 fork feature marker(s), 22 removed path(s)
upstream  v0.8.6, up to date
```

When upstream has a newer release the second line reads `upstream  <tag> available: fork.sh repin latest`. An installed app adds an `installed` line with its version, its build kind (fork or upstream) and its team. A staged build adds a `staged` line.

**`repin`** takes an upstream release into the tree.

```bash
bash scripts/fork.sh repin [latest|<tag>] [--no-test] [--resume]
```

The target is `latest`, the default, or a release tag `vX.Y.Z`. It merges the release into a copy of the tree under `~/Library/Caches/muesli-fork/repin-<tag>/`, so a conflict or a failed check changes nothing here. A rehearsal with no marker left that passes the check replaces `muesli-app/` and then runs the gate, which `--no-test` leaves out. `--resume` continues a rehearsal whose conflicts a person has resolved. It refuses uncommitted work under `muesli-app/` before it reads the network. The base itself prints `Already at <tag>.` and changes nothing. Section 4 is the whole procedure.

**`build`** builds from a copy at `~/Library/Caches/muesli-fork/src`, which leaves out `fork/`. Upstream's scripts write into their own tree, and `muesli-app/` sits in a cloud-synced folder, so the copy keeps this repo clean. It builds the LocalVQE runtime there when it is missing and signs with the first "Apple Development" identity or `MUESLI_SIGN_IDENTITY`. The signed app is staged in `~/Library/Caches/muesli-fork/stage/`.

`build` drives two upstream scripts. It always runs `scripts/build_native_app.sh release`, and it runs `scripts/build_localvqe.sh` when the runtime is missing. Read both before changing build behavior. The build signs with `scripts/MuesliLocalOnly.entitlements`, so the staged app carries no iCloud or APNs entitlement.

The gate is the suite list `TEST_FILTERS` in `scripts/fork.sh`. `repin` runs it after it swaps a new tree in. To run it by hand, from the system folder:

```bash
C="$HOME/Library/Caches/muesli-fork"; F=$(awk '/^readonly TEST_FILTERS=\(/{f=1;next} f&&/^\)/{f=0} f{gsub(/ /,"");printf "%s|",$0}' scripts/fork.sh); F=${F%|}; rsync -a --delete --filter='P native/muesli-native/local-vqe/lib/' --exclude=/fork/ muesli-app/ "$C/src/" && swift test --package-path "$C/src/native/muesli-native" --scratch-path "$C/spm/test" --filter "$F"
```

Always pass the filter. A run without it fails on an MLX error that is no regression.

The list also holds `AppConfigAppearanceTests`, `MeetingSummaryBackendTests`, `MeetingResummarizationPolicyTests` and `MeetingTemplateResolutionTests`. `ModelsTests` is left out on purpose, because two upstream tests in it print a decimal comma under some locales.

The list holds four guard suites too: `ComputerUseSettingsTests`, `UpdateFailureGuidanceTests`, `FeedbackCaptureTranscriptTests` and `MeetingRecordingWriterTests`. Each opens source files by name and asserts on their text, so the gate fails when a change to a comment or a file name breaks one.

A filter matches a suite by its type name. Before the files were renamed a filter also reached a second suite in a file whose name equalled the filter. The list now names five such suites on their own lines: `JaroWinklerTests`, `CustomWordMatcherApplyTests`, `MeetingSummaryCapNoticeTests`, `UpdateActionRoutingTests` and `SidebarHitAreaTests`.

The check after a build covers seven things: the deep signature, the bundle ID `com.muesli.app`, an empty `SUFeedURL`, a complete LocalVQE runtime, every fork setting known to the binary, the fork markers of `markers.json` and the Shortcuts metadata with the six actions of `SHORTCUT_ACTIONS` in `scripts/fork.sh`. The marker check proves that each fork feature is still in the binary. A change that adds an app intent adds its type name to that list. The ok line it prints ends with `fork settings, fork markers, Shortcuts metadata`. No identity is hardcoded, because this repo is public.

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
| `MUESLI_FORK_CACHE` | Build cache, staging and `repin` rehearsals. Defaults to `~/Library/Caches/muesli-fork`. |
| `MUESLI_FORK_BACKUP_DIR` | App backups. Defaults to `~/Library/Application Support/muesli-fork/backups`. |
| `MUESLI_SIGN_IDENTITY` | The signing identity. Defaults to the first "Apple Development" identity. |

Every command works under that one cache. `src` holds the build copy, `spm/release` and `spm/test` hold SwiftPM output, `stage` holds the signed app and `repin-<tag>` holds a rehearsal. Run one fork command at a time. When you run SwiftPM by hand in the copy, pass `--scratch-path` or set `MUESLI_SWIFTPM_SCRATCH_PATH`, so two builds never share a scratch path.

| Exit code | Meaning |
| --- | --- |
| `0` | Done, or already at the target |
| `1` | A step failed: a conflict, a failed check, test or build |
| `2` | Refused before any change: bad usage, uncommitted work, no rehearsal to resume, markers left, Muesli running |

### A second app beside the fork

`fork.sh` has no lane option and always builds `com.muesli.app`. To run a second build beside the installed fork, use upstream's `scripts/dev-test.sh` from the build copy. With no flag it builds `MuesliDev` with bundle ID `com.muesli.dev` and installs it to `/Applications/MuesliDev.app`. Its data lives in its own support folder, `~/Library/Application Support/MuesliDev`. `--lane A`, `B` or `C` builds `MuesliDevA`, `MuesliDevB` or `MuesliDevC`, with bundle IDs `com.muesli.dev.a`, `.b` and `.c` and matching support folders.

Prefer a fixed lane to a new bundle ID, because each new bundle ID asks for the macOS permissions again. Dev builds sign local-only by default. Leave `--cloud-entitlements` off, because iCloud sync stays off on this Mac. Do not delete a dev support folder or reset its permissions unless the operator asks.

---

## 4. TAKING AN UPSTREAM RELEASE

The tree differs from upstream in file and folder names and in comments, so a release comes in as a three-way merge per file: upstream at the base, upstream at the new release and the file here. `repin` does that in a copy and swaps the copy in only when no conflict marker is left and its check passes. Run every command from the system folder.

1. Commit everything under `muesli-app/`, then run `bash scripts/fork.sh repin latest`. With no conflict it names the new files, rewrites file names in upstream's new lines, checks file by file that no upstream change went missing, moves the base in `UPSTREAM.json`, swaps the tree in and runs the gate.

2. With conflicts it prints the report, says `Nothing in this repo changed.` and stops with exit 1. Open each file of the report under `~/Library/Caches/muesli-fork/repin-<tag>/tree/`. A conflict in a comment or a header takes upstream's code and the converted comment. A conflict in a fork feature keeps the feature and takes upstream's change around it. The frozen patch of that feature shows what the feature changed.

3. Run `bash scripts/fork.sh repin <tag> --resume`. It refuses while a conflict marker is left, and when `muesli-app/` changed since the rehearsal, which then has to be run again. When it says an upstream change was lost or mangled, fix the named files in the copy and run it again.

4. Convert the comments upstream brought. `python3 -I muesli-app/fork/conversion/convention_check.py muesli-app` counts them, `apply_mechanical.py` makes the edits that need no judgement and one worker slice does the rest, proven by `logic_diff.py`.

5. Write again the READMEs of folders whose files changed.

6. Run `bash scripts/fork.sh build`, which must end with its ok line, then quit Muesli, run `bash scripts/fork.sh install` and commit. The marker check of the build proves no fork feature was merged away.

Then check the two documents that point into the source:

- `python3 -I muesli-app/fork/conversion/check_catalog_anchors.py --catalog muesli-app/feature-catalog --root muesli-app` names each entry whose file, line or symbol moved. Repair each one.
- A new upstream feature gets a catalog entry and a playbook scenario. `python3 -I muesli-app/fork/conversion/check_playbook_scenarios.py --playbook muesli-app/manual-testing-playbook --catalog muesli-app/feature-catalog` must end with `violations=0` again.

### Measured cost

Measured on 2026-12-09 by running the merge tool on a copy of the tree against upstream `main`, which had changed 409 files since `v0.8.6`. No release newer than the base existed then. Of the 409 files the tool merged 223 with no conflict, left 49 with 106 conflict hunks, added 120, deleted 1, moved 9 renamed ones and skipped 7.

| Kind of conflict | Files | Hunks | Time per file |
| --- | --- | --- | --- |
| Comment: the fork's side differs from the old release in comments only | 33 | 61 | about 1 minute |
| Fork feature: the fork's side differs in code | 14 | 42 | about 1 to 4.5 minutes |
| Names and paths: `Package.swift` and one document | 2 | 3 | not timed |

The times are for an AI worker and the checks on its work, not for a person by hand. They come from three fixes: a comment file with 4 hunks at about 1 minute, a feature conflict in a test file with 1 hunk at about 1 minute and a feature conflict in a source file with 2 hunks at about 4.5 minutes. That last one needed a second try, because the first dropped a line upstream had added and gave a wrong reason for it. For an update of this size expect 1 to 2 hours for the conflicts, one at a time, and more if the large feature files are slow. The comment pass on upstream's new lines, the gate, the build and a review come on top and were not measured. The fixed files were not compiled, because the other conflicts stayed open.

The same upstream state merged into the tree from before the conversion gave 16 files and 40 hunks, in fork features and build files. So the conversion adds 33 files and 66 hunks: 32 are comment conflicts and one is a document that names a renamed file. That is about half an hour more. The renames add no other conflict, because the rename map finds each file. They do leave the old names in the headers of the 11 files upstream renamed.

### Conflicts without markers

A conflict of kind `exists`, `changed-here`, `binary`, `missing` or `type` writes nothing for the file, so no marker reminds anyone of it. `repin` lists these by name when it stops and again on `--resume`, and it does not wait for them to change, because leaving the file as it is can be the right answer. For each one, make upstream's change by hand in the copy or decide to leave the file.

- When you add or move a file by hand, add its entry to `fork/conversion/renames.json` of the copy. Without it the next update cannot find the file.
- When an upstream rename conflicted, move your version to the new name and remove the old file. A file left at the old name fails the fidelity check.
- When you delete a file, `repin` drops its map entry.

### What stays manual

- Resolving conflict hunks and the conflicts without markers.
- Keeping upstream's change while you resolve a conflict in a file the fork had already changed. The fidelity check judges whole files, so it cannot see a change lost there. Read the diff of the files that `fork-delta.txt` names.
- Upstream documents and scripts that mention a file in a way the rewrite cannot see. Mentions of `LLM.swift` are never rewritten, because that is also the name of an outside library.
- A new upstream target in `Package.swift`, which needs its README and its `exclude` entry.
- New upstream test suites, which the gate runs only once their names are in `TEST_FILTERS`.
- An upstream change to a vendored file whose license line moved.
- The header and section labels of a file upstream renamed. The merge moves the file and nothing rewrites them, so they keep the old name.
- A file the report marks `folder-name`. It still names a folder with capitals next to a slash.
- A feature upstream now ships on its own. Decide whether the fork keeps its version beside it.

Upstream tracks a few files that its own `.gitignore` lists, today `scripts/dev-test.sh`, which is tracked here. A plain `git add` leaves out a new file of that kind. `repin` names those it added, and `git add -f` stages them.

Before the commit, `git stash push -u -- muesli-app` sets an update aside, and the tree from before it also sits at `repin-<tag>/previous-tree`. A new rehearsal of the same tag keeps the earlier ones as `repin-<tag>.previous-1`, `-2` and so on, so resolved files are never deleted.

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

`status` reads the base, the newest release tag and the installed app. Online it exits 0.

```bash
bash scripts/fork.sh repin v0.8.6; echo "exit=$?"
```

On a committed tree it prints `Already at v0.8.6.` and `exit=0`, and changes no file. It names the tag of `UPSTREAM.json`.

The delta check needs the upstream base cloned to `$HOME/Library/Caches/muesli-fork/upstream/base`. Run both from the system folder. The first line clones the base when the folder is missing. It names the tag of `UPSTREAM.json`, today `v0.8.6`. Delete the folder when the base moves to a new release:

```bash
test -d "$HOME/Library/Caches/muesli-fork/upstream/base" || git -c advice.detachedHead=false clone -q --depth 1 --branch v0.8.6 https://github.com/Muesli-HQ/muesli.git "$HOME/Library/Caches/muesli-fork/upstream/base"
python3 -I muesli-app/fork/conversion/logic_diff.py --old-dir "$HOME/Library/Caches/muesli-fork/upstream/base" --new-dir muesli-app --renames muesli-app/fork/conversion/renames.json --expect muesli-app/fork/conversion/fork-delta.txt
```

Its last line is `delta=same files=56` today.

---

## 6. UPKEEP

When upstream ships a release, `status` names it. Follow section 4. The rehearsal folders under the cache can be deleted once the update is committed.

When upstream adds a file this repository should not carry, add its path to the remove list and delete the file from the tree.

Going back to the patch model means going back to the commit in `last_generated_commit`, which loses every later change to the tree.

If upstream ships the auto-record setting itself (upstream issue 801), go back to the signed upstream app. Feature 0002 only fixes a link in upstream's README, which is no reason to keep a fork. Features 0003 and later need their own decision in that case.

Keep `muesli-app/LICENSE` and `muesli-app/NOTICE` in place. They carry upstream's MIT terms and the Apache-2.0 notice for the vendored FluidAudio code.

---

## 7. RELATED

| Resource | What it is |
| --- | --- |
| [`../../scripts/fork.sh`](../../scripts/fork.sh) | The script behind all four commands, with its usage header and exit codes |
| [`../../scripts/README.md`](../../scripts/README.md) | The other scripts in this system |
| [`../../references/system-map.md`](../../references/system-map.md) | Where the fork sits in the system |
| [`../../references/cli-capabilities.md`](../../references/cli-capabilities.md) | The `muesli-cli` contract, which replaces upstream's agent skill |
| [`../../SKILL.md`](../../SKILL.md) | The meeting skill that works with the forked app |
| [`../LICENSE`](../LICENSE) | Upstream's MIT license |
| [`../NOTICE`](../NOTICE) | The Apache-2.0 notice for the vendored FluidAudio code |
| [Muesli upstream](https://github.com/Muesli-HQ/muesli) | The source this fork is based on |
