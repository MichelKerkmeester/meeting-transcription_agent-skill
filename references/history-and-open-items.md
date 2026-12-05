---
title: "Muesli Meetings History and Open Items"
description: "Dated timeline of every change to the operator's Muesli setup since it replaced Biscotti, the open items that belong to the operator, and the decisions already made."
trigger_phrases:
  - "muesli to do list"
  - "what is still open in muesli"
  - "what changed in muesli"
  - "muesli history"
importance_tier: normal
contextType: general
version: 1.0.0.0
---

# Muesli Meetings History and Open Items

Append to the timeline after every session that changes Muesli. Tick or remove an open item only on evidence or the operator's word.

---

## 1. OVERVIEW

### Purpose

Holds the decisions already made, so they stay made, and the list of what is still the operator's.

### When to Use

Read at the start of a session that will change something. Send the open items when the operator asks for the to-do list.

---

## 2. OPEN ITEMS FOR THE OPERATOR

| # | Item | Then the session does |
|---|---|---|
| 1 | Empty the Trash folders `Minutes-remnants-2026-11-28` (4.1 GB) and `Biscotti-remnants-2026-11-28` (13 GB). Muesli now holds its own copy of all 127 recordings | Nothing |

---

## 3. SETTLED DECISIONS

| Decision | Date | Reason |
|---|---|---|
| Time Turner and Muesli's scheduled recap stay off; recaps come from this skill | 2026-11-28 | No screen capture; the recap only needs meeting data |
| The system folder is its own public repository, git-ignored in AI Systems. Its tracked files carry no meeting content, email addresses or colleague names, and rules read names from `local-settings.json` | 2026-12-04, replacing the 2026-11-28 rule of a local repository with no remote | The operator chose to publish the skill and the fork. Meeting data still stays on this Mac |
| Meetings where the strategy person took part go to `Product Strategy`, except Communities meetings | 2026-11-28 | The operator's rule |
| Imported transcripts label the operator "Michel", not Muesli's "You" | 2026-11-28 | Matches the names used in the summaries |
| Imported meetings are `source = 'meeting'`, keeping their `meeting_imports` rows | 2026-11-28 | Native look and duration; re-imports still skip them |
| Imported transcripts are not re-transcribed | 2026-11-28 | The summaries were written from them |
| iCloud sync stays as found: off | 2026-11-28 | Not requested |
| The title-only mention of the strategy person (id 87) belongs in `Product Strategy` | 2026-12-01 | The operator's call on a title-only mention |
| A colleague's misheard first name gets one replacement entry | 2026-12-01 | The operator's word |
| The post-meeting hook is on and runs `scripts/file_new_meeting.py` only | 2026-12-01 | The operator's yes; it files by `filing.md` §2 and leaves unclear meetings unfiled |
| Muesli auto-exports each new meeting's notes as Markdown to `meeting-notes/` in this folder | 2026-12-01 | The operator's choice over Drive or a vault. MEGA does not sync it: `~/MEGA/.megaignore` excludes this whole folder |
| `alignment pt #2` (id 134) belongs in `Product Strategy` | 2026-12-01 | The operator's call; its namesake sits there |
| New meetings transcribe with `parakeet-v3` (`fluidaudio`, `FluidInference/parakeet-tdt-0.6b-v3-coreml`). Dictation keeps `parakeet-unified` | 2026-12-02 | The operator's choice. It beat `parakeet-unified` on two of three clips, and the better readers cannot run on meetings ([`improving-meetings.md`](./improving-meetings.md) §4) |
| `README.md` is written for a future public repository and names nothing private. The folder stays private until its private files are split out | 2026-12-02 | The operator's choice. Packet `specs/personal/muesli/004-external-style-readme` |
| Notes exports live in a tree under `meeting-notes/` that mirrors Muesli's folders, unfiled meetings at the top level. The hook moves each new export into place | 2026-12-02 | The operator's choice over leaving them flat ([`filing.md`](./filing.md) §5). Packet `specs/personal/muesli/005-library-optimize-and-export` |
| For the summary review of packet 005 only, meeting content may go to OpenAI through cli-codex (`gpt-6-luna`, xhigh, fast tier). The boundary in `AGENTS.md` stands for every other task | 2026-12-02 | The operator's exception for this one task, asked after being told the boundary forbids it |
| `context/` is gone for good. Documents written from meetings go in `meeting-notes/`, next to the meeting's export in its Muesli folder. They never start with an export's `# Title` and `**Date:**` lines, because `export_notes.py --all` removes a file with a matching header as an older copy | 2026-12-03 | The operator removed `context/` and named `meeting-notes/` as the place for these documents |
| Brainstorm ideas may go to the team's ClickUp product pages as ideas only: no names, quotes, meeting numbers or dates. The boundary in `AGENTS.md` stands for every other task | 2026-12-03 | The operator's choice after being told the boundary covers ClickUp. Packet `specs/personal/muesli/005-library-optimize-and-export` |
| The meetings recorded in the app (not imported) may be re-transcribed with `parakeet-v3`. Imported meetings still are not | 2026-12-03 | The operator's choice of all 14 with audio, kept after seeing that clock times and the microphone/call split are lost ([`improving-meetings.md`](./improving-meetings.md) §4) |
| Muesli runs a personal fork so detected Slack calls record with no click. Upstream declined that setting (issue #666, false positives). The fork adds `auto_record_detected_meeting_platforms` and nothing else. Each upstream release means `scripts/fork.sh repin latest`, then a build and an install. If upstream ships the setting (issue #801), the fork goes | 2026-12-04 | The operator wants every Slack call recorded. The built-in pop-up waits for a click and closes after 15 seconds |

---

## 4. TIMELINE

| Date | Change |
|---|---|
| 2026-11-28 | Minutes removed with every remnant (to the Trash). Biscotti export converted to a Granola-format CSV; 127 of 130 meetings imported through Muesli's Granola importer (3 were empty) |
| 2026-11-28 | Imported meetings reshaped: notes onto Muesli's Auto sections plus Biscotti's extras, transcripts into `[HH:mm:ss] Name: text`, 19 people linked, source set to `meeting`, folders created. A word-by-word check found no lost text |
| 2026-11-28 | The operator renamed and restructured the folders. The strategy person's meetings moved to `Product Strategy` (ids 9 and 75). The Communities one stayed |
| 2026-11-28 | Biscotti removed with every remnant (to the Trash). Before that, its 127 mic and system recordings were mixed into one `.m4a` each under `meeting-recordings/` and attached; durations now come from the audio |
| 2026-11-28 | Templates **Barter Meeting** (default) and **Barter Daily** added; 33 custom words added (34 in total) |
| 2026-11-28 | This system and skill created; spec packet `specs/personal/muesli/001-muesli-meetings-skill` |
| 2026-11-28 | The skill moved from its own nested folder to this folder's root, and the two READMEs became one. Nothing in Muesli changed |
| 2026-11-29 | The router gained a status intent and the keywords three playbook prompts were missing (v1.1.1.0) |
| 2026-11-30 | 67 daily meetings moved into the operator's new subfolders under `Daily - Direction Switch`: 26 to `D. Direction Switch`, 25 to `D. Side Quests`, 15 to `D. Product`, 1 to `D. Data & ML`. The old top-level daily folders are empty. Filing rules 3 to 6 now point at the subfolders. Backups `muesli-backup-2026-11-30-100329-before-move.db` (taken before the Product move; the three same-second runs share one name) and `muesli-backup-2026-11-30-100330-before-move.db` |
| 2026-12-01 | Summary notes of Brand Integration (id 141) rewritten through `update-notes`: speakers named only where the transcript ties a line to a person, a misheard first name corrected, owners added to three action items, Bol and Albert Heijn spelled out. Transcript untouched. Original notes kept as `notes-backup-141-2026-12-01.md` in the Muesli folder |
| 2026-12-01 | Skill upgraded to 1.1.2.0: `cli-capabilities.md`, `improving-meetings.md`, `scripts/vocabulary.py`, the vocabulary and structure reviews, four catalog entries and four playbook scenarios. Measured: custom words do not reach meeting transcripts (28 "Michelle" in meetings 134 to 141; upstream issue #414), while `transcribe --dictionary` corrects them. The system map's folder list now matches the live tree. Nothing in Muesli changed. Packet `specs/personal/muesli/002-skill-upgrade-cli-and-workflows` |
| 2026-12-01 | Review fixes folded into 1.1.2.0: the router matches whole words and its two keyword lists agree, a missing reference is reported, `AGENTS.md` names the summary call as the one outside-service exception and lists the new references, and `vocabulary.py` guards its export path and date range. Nothing in Muesli changed |
| 2026-12-01 | Open items settled on the operator's answers. Meeting 87 moved from `Random` to `Product Strategy` (backup `muesli-backup-2026-12-01-232219-before-move.db`). A custom word for a misheard colleague name added (35 in total). The post-meeting hook turned on with `scripts/file_new_meeting.py`, tested on meeting 139, which it filed into `D. Product`. Auto-export of notes to `meeting-notes/` turned on. Settings backup `config-backup-2026-12-01-232220.json`. Four-clip model comparison run, nothing changed. Packet `specs/personal/muesli/003-library-open-items` |
| 2026-12-01 | The six meetings left unfiled before the hook moved on the operator's yes: 141, 137 and 134 (`alignment pt #2`, the operator's call) to `Product Strategy`, 140 to `D. Direction Switch`, 138 to `D. Product`, 135 to `D. Side Quests`. Backups `muesli-backup-2026-12-01-235217-before-move.db` to `-235225-`. 0 unfiled. `whisper-large-turbo` tested on the three clips, and the CLI downloaded its model. Nothing in the settings changed |
| 2026-12-02 | Meeting model switched from `parakeet-unified` to `parakeet-v3` on the operator's choice, with Muesli closed (backup `config-backup-2026-12-02-090008.json`). After relaunch the setting held, dictation kept `parakeet-unified`, and `status.sh` exited 0. Existing meetings are not re-transcribed. Packet `specs/personal/muesli/003-library-open-items` |
| 2026-12-02 | `README.md` rewritten as a public-style front page that names nothing from this library. Nothing in Muesli changed. Packet `specs/personal/muesli/004-external-style-readme` |
| 2026-12-02 | The home folder path left `AGENTS.md`. Every spec doc now names no meeting title, meeting id, team member or transcript quote, and the packets' scratch copies of old references moved to the git-ignored `context/spec-scratch/`. Nothing in Muesli changed. Packet `specs/personal/muesli/004-external-style-readme` |
| 2026-12-02 | The operator renamed this folder to `Muesli Meeting Transcriptions`. The AI Systems `.gitignore` line and the path in `USER-GUIDE.md` now use the new name. `specs/` is tracked by this folder's own repository, with `specs/personal/` git-ignored and an empty `specs/system/` track, as in Media Editor. The hook and export paths in Muesli's settings still name the old folder and wait for Muesli to close. Packet `specs/personal/muesli/004-external-style-readme` |
| 2026-12-02 | With Muesli closed, the hook and notes export now point at the renamed folder (backup `config-backup-2026-12-02-104021.json`), and the empty `meeting-notes/` folder was created. After relaunch both settings held and every `status.sh` line read `ok`. `README.md` now links the Muesli repository and has an install step taken from it. Packet `specs/personal/muesli/004-external-style-readme` |
| 2026-12-02 | A fresh writer reworded `README.md`, `USER-GUIDE.md`, `specs/personal/README.md` and `changelog/v1.1.2.0.md` against the Human Voice Rules and the house front pages. Facts, commands and links unchanged. The one hard HVR finding is gone, and every validator still reports 0 issues. Nothing in Muesli changed |
| 2026-12-02 | The changelogs no longer name a colleague, a misheard name, a meeting id, a folder or the company: `v1.1.2.0.md` and `v1.0.0.0.md` now use generic wording. A scan against every meeting title and participant name in the library, read-only, finds nothing in `changelog/`. Nothing in Muesli changed |
| 2026-12-02 | The operator created the public repository `meeting-transcription-agent-cli-skill` (only a `LICENSE` pushed) and removed `CLAUDE.md`. The README badges and clone URL now use that name, and the README and playbook point agents at `AGENTS.md`. Nothing in Muesli changed |
| 2026-12-03 | Code Mode came back on Node 24 (nvm v24.23.0 beside the default v26; its sandbox has no Node 26 build) with Peekaboo 4.9.10 as the `peekaboo` manual. Through it, and System Events for Muesli's confirmation dialog, the 14 meetings recorded in the app with audio were re-transcribed with `parakeet-v3`, one at a time. Backups first: `muesli-backup-2026-12-03-111022-before-retranscribe.db`, and `notes-backup-ID-2026-12-03.md` and `transcript-backup-ID-2026-12-03.txt` per meeting. The doubled microphone and call lines are gone; clock times and the microphone/call split are lost (`improving-meetings.md` §4). Packet `specs/personal/muesli/005-library-optimize-and-export` |
| 2026-12-03 | Every summary with notes (142) reviewed against its transcript through cli-codex (`gpt-6-luna`, xhigh, fast tier, four at once), the operator's one-task exception. A local checker let a change through only with a quoted transcript line and unchanged headings: 128 summaries corrected with 752 changes, 14 already right, all written through `update-notes` and read back with the transcript unchanged. Regenerated summaries were saved as `notes-backup-ID-2026-12-03-before-review.md` first. The review tooling and its output stay in the git-ignored `context/review-005/` |
| 2026-12-03 | Skill 1.1.3.0: `scripts/export_notes.py` writes every export into a `meeting-notes/` tree that mirrors Muesli's folders, byte for byte in Muesli's format, and the post-meeting hook starts it after filing. 144 exports written; the hook moved the next two meetings' exports into place by itself. Filing rules and the system map use the `Dailies` name, settling the old rename item |
| 2026-12-03 | The two dailies recorded after the review were reviewed the same way on the operator's "Review only": both applied, read-backs matched, transcripts unchanged, exports refreshed. They keep their live transcripts. |
| 2026-12-03 | The afternoon brainstorm, filed under Product Strategy by the hook, was reviewed the same way on the operator's request: applied, read-back matched, transcript unchanged, export refreshed. It keeps its live transcript. |
| 2026-12-03 | The brainstorm's ideas went onto four ClickUp product pages through Aside, ideas only: Discovery (brand pages, For Me feed), Gamification (badges, weekly quest, creator groups), Loyalty (gift cards, cash rewards) and Value (superconverter label). Each page read back in a fresh tab. Community stayed as it was |
| 2026-12-03 | On the operator's request, the Brand Passport block on Gamification gained a suggestions list (stamps, pages, milestone rewards, discovery, game feel, brand side, fair play, a test). The Superconverter Label on Value gained the conversion tiers, privileges and warning signs from the older Superconverters page in Product Context. The operator removed `context/`, which held the brainstorm ideas document and the review tooling |
| 2026-12-04 | Fork build of Muesli 0.8.6 installed (packet `specs/personal/muesli/006-slack-call-auto-record`). Detected Slack calls start recording with no click. Backups: the upstream app at `~/Developer/backups/Muesli-0.8.6-upstream-2026-12-04.app` and `config-backup-2026-12-04.json`. Status before and after: 154 meetings, 3 unfiled, quick_check ok. Live Slack huddle test pending |
| 2026-12-04 | The fork moved into this repo: upstream source in `muesli-app/`, the pin in `fork/UPSTREAM.json`, the change in `fork/patches/` and `scripts/fork.sh` for `status`, `repin`, `build` and `install` (packet `specs/personal/muesli/007-fork-in-repo-and-repin`). A repin rehearses outside the repo and changes nothing when a patch conflicts |
| 2026-12-04 | On the operator's request the fork layer moved to `muesli-app/fork/`, and upstream's `CLAUDE.md` and `skills/` left the tree. The pin's remove list drops both again on every repin. What the two native skills knew that this skill lacked went into `references/cli-capabilities.md` and `muesli-app/fork/README.md` |
| 2026-12-04 | On the operator's yes, `AGENTS.md` §1 now describes this folder as its own public repository, replacing the rule of a local repository with no remote. The settled decision and the privacy catalog entry say the same |
| 2026-12-04 | A second fork patch drops the sentence in upstream's `README.md` that linked to the removed `skills/muesli-agent/SKILL.md`. A repin rehearsal applied both patches and rebuilt the tree byte for byte |
| 2026-12-04 | On the operator's request only the fork stays on this Mac. The upstream app copy from `~/Developer/backups/` and the older fork build that `install` backed up went to the Trash, and their stale launch entries were removed. Status after: 154 meetings, 3 unfiled, quick_check ok |
| 2026-12-04 | On the operator's choice, colleague first names left every tracked file. The filing rule now says "the strategy person", whose name stays in `local-settings.json`, and examples use roles or `<name>`. Older commits still hold a few first names. `AGENTS.md` §1 now says so instead of claiming names never entered the repository |
| 2026-12-05 | Fork patch 0003 hardens the meeting hook runner. The hook log now records the exit status the process reports and names a signal when one killed the hook, `meeting-hook.log` rotates into `meeting-hook.log.1` past 1 MiB, and the hook payload gains the optional keys `title`, `startedAt`, `durationSeconds` and `source` with `schemaVersion` still 1. The test gate in `scripts/fork.sh` became the `TEST_FILTERS` list. Built and staged, not installed yet |
| 2026-12-05 | Fork patch 0004 makes the dictionary threshold control honest and the import readable. The slider, the text field and the model share one range of 70 to 95 percent and the slider end label reads 95%. An import reports how many thresholds it adjusted, and an unreadable file names the cause: not JSON, the wrong shape, or an entry number with a missing or invalid field. `muesli-cli transcribe --dictionary` calls the same decoder and is unchanged. The suites `CustomWordDictionaryTests`, `CustomWordMatcherTests` and `DictionaryFileOperationsTests` joined the test list in `scripts/fork.sh`. Built and staged, not installed yet |
| 2026-12-05 | Fork patch 0005 makes a multi-word global search match every document that holds all its words in any position, in the app and through the new read-only `muesli-cli meetings search`. Each word is quoted and required, a part in double quotes stays one phrase and operator characters read as plain words. The command opens the database read-only, installs no schema and reports a missing index with a fix. The chat history lookup keeps its literal phrase and `DictationStore.swift` is unchanged, because the folder list already uses its chronological index and a new guard test checks it. The suites `GlobalSearchTests`, `GlobalSearchWorkerTests`, `MuesliCLITests` and `ForkQueryPlanTests` joined the test list in `scripts/fork.sh`. Not installed yet |
| 2026-12-05 | Fork patch 0006 lets the templates manager export custom meeting templates to a JSON file and import them back. An import adds new names, updates a changed prompt or icon in place, skips identical or empty entries and states the counts. It also reads an app config file. A re-summarize keeps a stored template prompt when the stored name is missing. The suites `CustomMeetingTemplateCodecTests`, `MeetingTemplateFileOperationsTests` and `MeetingTemplatesDefaultFallbackTests` joined the test list in `scripts/fork.sh`. Not installed yet |
| 2026-12-05 | Fork patch 0007 lets calendar auto-record act on an event that started up to ten minutes ago, instead of only within 90 seconds. The window never reaches past the event's end and the start prompt keeps its 90 seconds. The file name still says Chime because Chime detection was dropped, and the patch holds no Chime code. The suites `MeetingCandidateResolverTests`, `MeetingNotificationControllerTests` and `GoogleCalendarTests` joined the test list in `scripts/fork.sh`. Not installed yet |
| 2026-12-05 | Fork patch 0008 adds two config keys for meeting summaries. `meeting_summary_output_language` makes the notes come out in the language it names, and `meeting_summary_max_transcript_characters` caps the transcript characters sent to the summary model, with 0 meaning no cap. With both keys at their defaults the prompts do not change. The suite `MeetingSummaryClientTests` joined the test list in `scripts/fork.sh`. Not installed yet |
| 2026-12-05 | Fork patch 0009 makes a repeated export of the same meeting replace its earlier export file instead of adding a numbered copy, which diverges from upstream on purpose because finished meetings are resumed. A small index file, `meeting-markdown-export-index.json` in the Muesli support folder, maps each meeting id and format to the path last written with its content kind, size and modified time. A file is replaced only when it is still a plain file in the export folder, belongs to that meeting, holds the same kind of content and still has the recorded size and modified time, so an edited file gets a new numbered copy instead. A failed replace keeps the old entry and logs both paths. A file the filing hook moved away is never touched, and the export then writes a new file as before. The bytes of a first export do not change. `meeting-markdown-export.log` now rotates into `meeting-markdown-export.log.1` past 1 MiB, and a failed rotation leaves the old `.log.1` in place and logs one line. The suite `MeetingMarkdownAutoExporterTests` joined the test list in `scripts/fork.sh`. Built and staged, not installed yet |

Backups from that day, in `~/Library/Application Support/Muesli/`: `muesli-backup-before-biscotti-optimize-2026-11-28.db`, `muesli-backup-before-audio-templates-2026-11-28.db`, `config-backup-2026-11-28.json`.
