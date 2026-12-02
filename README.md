<div align="center">

# Muesli Meeting Transcriptions - Agent Skill

[![GitHub Stars](https://img.shields.io/github/stars/MichelKerkmeester/meeting-transcription-agent-cli-skill?style=for-the-badge&logo=github&color=fce566&labelColor=222222)](https://github.com/MichelKerkmeester/meeting-transcription-agent-cli-skill/stargazers)
[![License](https://img.shields.io/github/license/MichelKerkmeester/meeting-transcription-agent-cli-skill?style=for-the-badge&color=7bd88f&labelColor=222222)](LICENSE)
[![Last Commit](https://img.shields.io/github/last-commit/MichelKerkmeester/meeting-transcription-agent-cli-skill?style=for-the-badge&color=5ad4e6&labelColor=222222)](https://github.com/MichelKerkmeester/meeting-transcription-agent-cli-skill/commits/main)

<a href="https://www.buymeacoffee.com/michelkerkmeester"><img src="https://raw.githubusercontent.com/MichelKerkmeester/skilled-agent-harness_spec-driven-loops/main/.github/buy-me-a-coffee.png" alt="Buy me a coffee" width="184" /></a>

**[What you get](#2--what-you-get)** · **[Quick start](#3--quick-start)** · **[Make it yours](#5--make-it-yours)** · **[FAQ](#9--faq)**

</div>

&nbsp;

## 1. 📝 OVERVIEW

A meeting assistant in a folder: it keeps your Muesli library in order. Ask for a daily recap or your open action items, or say "file my new meetings". An AI agent does it from the meetings on your own Mac.

[Muesli](https://github.com/Muesli-HQ/muesli) is an open-source macOS app that records your meetings, transcribes them on your Mac and writes notes. This skill teaches an agent how your library is set up: where Muesli keeps everything, your folders and the rules for filing into them, how to build a recap from meeting data and which changes need the app closed. A new session knows all of that without rediscovering it.

It reads through Muesli's own `muesli-cli` and a few small scripts. It writes only through paths that leave a rollback. A database or settings change waits until Muesli is closed and a dated backup exists, and every change is read back before the agent reports it.

Runs in Claude Code, Codex, OpenCode, Pi or any agent CLI that reads `AGENTS.md`

**What's inside**

- **Recaps Without Screen Capture** - daily and weekly recaps built from notes and transcripts, decision-first, with owners and the meeting each point came from
- **Open Action Items** - the unticked items from Muesli's summaries and your own written notes, grouped by owner
- **Filing Rules** - your ordered folder rules, applied in order, with a question whenever a meeting sits on the edge of a rule
- **Guarded Folder Move** - the move `muesli-cli` has no command for, done with the app closed, after a backup, with a read-back per meeting
- **Post-Meeting Filing Hook** - Muesli calls it when a meeting ends, it files the meeting when a rule clearly decides and it logs every decision
- **Safe Notes Edits** - one line of a summary changed through the CLI, while your written notes stay untouched
- **Templates and Vocabulary** - snapshots of your meeting templates and custom words for restoring after a reset, plus a scan for names Muesli mishears
- **Meeting Improvement** - corrected reading copies, model comparisons on short clips, speaker names only where the transcript proves them, and a summary review
- **One Status Check** - a read-only command that reports the library, recordings, folders, templates, hook and privacy settings in under a second
- **Checks** - a feature catalog with 13 entries and a manual testing playbook with 14 scenarios

&nbsp;

## 2. 🎁 WHAT YOU GET

### 📋 Recaps From the Meetings Themselves

Muesli's own daily recap runs only with Time Turner on, and Time Turner captures your screen. This skill writes the recap from the meeting notes and transcripts instead, so screen capture can stay off.

- Ask for `daily recap` or `weekly recap` and the reply leads with what was decided
- Every point names its owner and the meeting it came from
- A meeting without notes is named as such, never filled in from memory

### 🗂️ Filing the CLI Has No Command For

`muesli-cli` has no command to move a meeting between folders. `scripts/move_meetings.py` makes that move safely.

- It refuses to write while Muesli runs, because the app can overwrite a change made under it
- It backs up the database first and names the backup
- `--dry-run` shows the old and new folder per meeting and writes nothing
- After the move, each meeting is read back through the CLI

### 🪝 New Meetings File Themselves

Muesli can run a program when a meeting ends. Point it at `scripts/file_new_meeting.py` and each new meeting files itself where a rule clearly decides.

- It files only a meeting that has no folder yet, so it never overrides your own choice
- A meeting that matches no specific rule stays unfiled for you or the next session, so nothing lands in a catch-all folder by default
- Every decision is one line in `meeting-hook-filing.jsonl` beside Muesli's database, which doubles as the rollback
- It may write while Muesli runs, because Muesli itself sets a meeting's folder only through a one-column update

### ✍️ Notes Without Losing Yours

Each meeting holds two kinds of notes: the summary Muesli generates from a template and the notes you type. `muesli-cli meetings update-notes` replaces the whole summary and never reaches your written notes. To tick off one summary item, the agent saves the summary, rewrites it with one line changed and reads it back.

### 🔤 Words Muesli Mishears

`scripts/vocabulary.py scan` counts misheard names across stored transcripts and summaries, and `scripts/vocabulary.py export` writes a key-free dictionary for `transcribe --dictionary`. Muesli applies custom words to dictation and CLI transcription, not yet to meeting transcripts, so the skill corrects names in a meeting's notes instead.

### 🔒 Private by Default

- Meeting content stays on your Mac, in Muesli and this folder, and never goes into a request to an outside service from the skill
- Muesli's `config.json` holds API keys, so the agent reads named settings only and never prints the file
- Time Turner and iCloud sync stay off unless you say yes
- `status.sh` fails when the hook or the notes export points anywhere but this folder
- `meeting-notes/`, where Muesli can export each meeting's notes, is git-ignored

&nbsp;

## 3. 🚀 QUICK START

| You need | Version |
|---|---|
| macOS | An Apple Silicon Mac on macOS 14.2 or later, as Muesli requires |
| [Muesli](https://github.com/Muesli-HQ/muesli) | Installed in `/Applications`, with its bundled `muesli-cli`. Built and tested on 0.8.6 |
| Python | 3.9 or later, the `python3` that ships with macOS is enough |
| `sqlite3` | The one that ships with macOS |
| An agent | Claude Code, Codex, OpenCode, Pi or any agent CLI that reads `AGENTS.md` |

### Install Muesli

Skip this step if Muesli already runs on your Mac. These steps come from the [Muesli repository](https://github.com/Muesli-HQ/muesli#install).

1. Download the latest `.dmg` from [Muesli's releases](https://github.com/Muesli-HQ/muesli/releases), open it and move Muesli to Applications. Or install it with Homebrew:

   ```bash
   brew install --cask muesli
   ```

2. Open Muesli and follow its onboarding. Meetings need the **Microphone** and **System Audio Recording** permissions. Pick a speech model in the **Models** tab, which downloads it.
3. Record one short meeting, so the library has something to read.
4. Check that the bundled CLI answers. It ships inside the app and lists the commands your version supports:

   ```bash
   /Applications/Muesli.app/Contents/MacOS/muesli-cli spec
   ```

Muesli's own [CLI quickstart](https://muesli.works/docs/) and [coding agent guide](https://muesli.works/docs/agents/) explain the CLI this skill builds on.

### Clone the Repository

```bash
git clone https://github.com/MichelKerkmeester/meeting-transcription-agent-cli-skill.git
cd meeting-transcription-agent-cli-skill
```

### Replace the Examples First

The filing rules, the hook's rules, the template names and the vocabulary in this repository are examples from one library. Replace them with your own before you let the agent file anything. [Section 5](#5--make-it-yours) lists each place.

### Open It in Your Agent

Start your agent in this folder. Claude Code, Codex, OpenCode, Pi and other agents read `AGENTS.md`. It loads `SKILL.md`, and the agent works as your Muesli operator from then on.

`muesli-cli` is not on your `PATH`. The skill always calls it by its full path:

```bash
/Applications/Muesli.app/Contents/MacOS/muesli-cli info
```

### Verify Installation

```bash
bash scripts/status.sh
```

Each area line starts with `ok` and the script exits 0. A line starting with `FAIL` names what is off, and the script then exits 1. On a fresh clone, the templates line fails until it names your own templates.

### First Use

Ask the agent:

```text
daily recap
```

Or gather one day yourself:

```bash
python3 -I scripts/collect_meetings.py --from 2026-12-01 --to 2026-12-01
```

Each meeting prints as one block, newest first, with its folder, people and recap sections. A day without meetings prints `No meetings match.`

Rehearse a move before making one:

```bash
python3 -I scripts/move_meetings.py --dry-run --to "<folder>" <meeting-id>
```

It prints the old and new folder per meeting, then `Dry run: nothing written.` Drop `--dry-run` only with Muesli closed.

&nbsp;

## 4. 🗺️ HOW IT WORKS

Every request follows the same path. The session orients on the system map, checks the live state and reads what it needs. When it changes something, it does so through a path that leaves a backup, then reads the change back and records it before it reports.

```text
┌──────────────────────────────────┐
│ your request                     │
└────────────────┬─────────────────┘
                 ▼
┌──────────────────────────────────┐
│ SKILL.md and ROUTER.md:          │
│ system map plus topic references │
└────────────────┬─────────────────┘
                 ▼
┌──────────────────────────────────┐
│ status.sh, collect_meetings.py   │
│ and muesli-cli read the library  │
└────────────────┬─────────────────┘
                 ▼
┌──────────────────────────────────┐
│ update-notes or move_meetings.py │
│ write, with a rollback           │
└────────────────┬─────────────────┘
                 ▼
┌──────────────────────────────────┐
│ read back, status.sh, history    │
│ line, plain-language reply       │
└──────────────────────────────────┘
```

### Smart Router

`ROUTER.md` matches the request against intent keywords as whole words and loads at most two topic references beside the system map: filing, recaps and actions, templates and vocabulary, improving meetings, CLI capabilities, the data model or the history. A request that is not about the Muesli library matches nothing, and the agent says so instead of loading a near miss.

### Writes Wait for a Closed App

Muesli keeps meetings in memory and writes them back. A database or settings change made while it runs can be overwritten. So every write other than `update-notes` and the hook waits until the app is closed and a dated backup exists. The agent quits and relaunches Muesli itself and tells you.

### A Record of Every Change

Each change gets a dated line in `references/history-and-open-items.md`, beside the open items and the decisions you settled. A new session reads it before changing anything, so a settled decision stays settled.

&nbsp;

## 5. 🧩 MAKE IT YOURS

| What | Where | Change it to |
|---|---|---|
| Folder rules | `references/filing.md` §2 | Your folders and the order the rules apply in |
| Hook rules | `TITLE_RULES` and the participant rule in `scripts/file_new_meeting.py` | The same rules, as title patterns the hook can match |
| Meeting templates | `assets/config-snapshot/meeting-templates.json` and the template names `scripts/status.sh` checks | Your own templates |
| Vocabulary | `assets/config-snapshot/custom-words.json` | Your own custom words, from Muesli's Dictionary tab |
| History | `references/history-and-open-items.md` | A fresh timeline that starts with your setup |
| Operator guide | `USER-GUIDE.md` | Your own steps in Muesli |

Then turn on the two automations, if you want them. Ask the agent, which changes Muesli's settings with the app closed and a backup taken:

- **Filing hook** - `meeting_hook_enabled` on, `meeting_hook_path` set to the full path of `scripts/file_new_meeting.py`
- **Notes export** - `auto_export_markdown_enabled` on, `auto_export_markdown_folder_path` set to this folder's `meeting-notes/`

`bash scripts/status.sh` then prints `hook: on` and `export: on`.

&nbsp;

## 6. 🛡️ SAFETY RULES

**Always**

- Treat the live library as the truth and read the folder tree before filing
- Quit Muesli and save a dated backup before any write outside `update-notes`, then relaunch and read the result back
- Build recaps only from notes and transcripts
- Name a speaker only where the transcript ties the line to that person

**Never**

- Print `config.json` or any API key in it
- Edit a transcript, delete a meeting or delete a recording
- Create, rename or delete a folder, which stays yours in the app
- Turn on Time Turner or iCloud sync, re-transcribe or re-summarize a meeting without your yes

&nbsp;

## 7. 🧪 BENCHMARKS AND CHECKS

| Command | What it checks | Expected result |
|---|---|---|
| `bash scripts/status.sh` | App, library, recordings, folders, templates, vocabulary, hook, export and privacy, read-only | Exit 0 and no `FAIL` line |
| `python3 -I scripts/move_meetings.py --dry-run --to <folder> <id>` | A move without writing | `Dry run: nothing written.` |
| `printf '<event>' \| scripts/file_new_meeting.py --dry-run` | One hook decision without writing to the database | A journal line with `dry-run` and the folder it would pick, or the reason it would not file |
| The scenarios in [the playbook](manual-testing-playbook/manual-testing-playbook.md) | 14 conversations over recaps, filing, notes, improvement and safety | Each scenario's pass criteria |

The skill package, catalog, playbook and README validators come from the `sk-doc` skill of the Skilled framework, which lives outside this repository. Run reports go under `benchmark/reports/`.

&nbsp;

## 8. 🗂️ REPOSITORY STRUCTURE

```text
.
├── AGENTS.md                  entry point: identity, boundaries and the change protocol
├── SKILL.md                   the skill: workflow, rules and references
├── ROUTER.md                  intent signals, resource map and loading levels
├── README.md                  this guide
├── USER-GUIDE.md              your own steps in Muesli
├── references/                eight topic references, the system map always first
├── scripts/
│   ├── status.sh              the read-only status check
│   ├── collect_meetings.py    the read-only meeting digest for recaps and filing
│   ├── move_meetings.py       the guarded folder move
│   ├── file_new_meeting.py    the post-meeting filing hook
│   └── vocabulary.py          the key-free dictionary export and the mishearing scan
├── assets/config-snapshot/    meeting templates and custom words for restoring
├── feature-catalog/           13 entries in five groups
├── manual-testing-playbook/   14 scenarios in five groups
├── benchmark/                 run reports
├── changelog/                 release notes
├── context/                   your own reference files, only its README is tracked
└── meeting-notes/             exported notes, git-ignored
```

&nbsp;

## 9. ❓ FAQ

### Why not use Muesli's own daily recap?

It runs only when Time Turner is on, and Time Turner captures your screen. The skill writes the recap from meeting data instead.

### Why does a folder move need the app closed when a notes edit does not?

`update-notes` is Muesli's own supported write path. A folder move goes straight to the database, which the running app can overwrite.

### Why may the hook write while Muesli runs?

Muesli sets a meeting's folder only through a one-column update, so it never writes an older folder back over the hook's. The hook also writes only when the meeting has no folder yet.

### Can I still reorganise folders in Muesli?

Yes, in the app. The skill reads the live tree before it files anything, and it never creates, renames or deletes a folder.

### Does any of my meeting content leave my Mac?

Not through the skill. Muesli's own summary call goes to the backend you chose in its settings, and that is the one exception.

&nbsp;

## 10. 🔧 TROUBLESHOOTING

**`move_meetings.py` says Muesli is running**

The script refuses to write under a running app. Quit Muesli from its menu bar, or run `osascript -e 'tell application "Muesli" to quit'`, then run it again.

**`status.sh` prints a `FAIL` line for templates**

A reset or update removed your templates, or the check still names the example templates. Restore them from `assets/config-snapshot/` per `references/templates-and-vocabulary.md`, or update the names the check expects.

**`status.sh` fails on the hook or the export**

One of them points outside this folder. Point it back at `scripts/file_new_meeting.py` or `meeting-notes/`, or turn it off.

**A new meeting stayed unfiled**

No specific rule matched, or a rule needed your answer. Read the last line of `meeting-hook-filing.jsonl` and of `meeting-hook.log` in Muesli's data folder, then ask the agent to "file my new meetings".

**A folder rule names a folder that no longer exists**

You renamed or removed it in the app. The agent stops and asks, and never creates or renames a folder.

**A tick-off did not change the meeting**

The item sits in your written notes, which `update-notes` cannot reach. Tick it in the app.

&nbsp;

## 11. 📚 RELATED DOCUMENTS

**Start here**

- **[→ Agent Bootstrap](AGENTS.md)** - identity, boundaries and the change protocol
- **[→ Muesli Meetings Skill](SKILL.md)** - workflow, rules and references
- **[→ User Guide](USER-GUIDE.md)** - your own steps in Muesli
- **[→ Router](ROUTER.md)** - intent map, resource map and loading levels

**References**

- **[→ System Map](references/system-map.md)** - the app, its data, the CLI and how each part is changed
- **[→ Filing](references/filing.md)** - folder rules, the move procedure, the structure review and the hook
- **[→ Recaps and Actions](references/recaps-and-actions.md)** - daily and weekly recaps, action items, questions across meetings
- **[→ Templates and Vocabulary](references/templates-and-vocabulary.md)** - notes, templates, custom words and the vocabulary review
- **[→ Improving Meetings](references/improving-meetings.md)** - reading copies, model comparison, speaker names and summary review
- **[→ CLI Capabilities](references/cli-capabilities.md)** - every `muesli-cli` command, model and dictionary format
- **[→ Data Model](references/data-model.md)** - tables, triggers and the write procedure
- **[→ History and Open Items](references/history-and-open-items.md)** - timeline, open items and settled decisions

**Checks and releases**

- **[→ Feature Catalog](feature-catalog/feature-catalog.md)** - what the skill does today, with source anchors
- **[→ Manual Testing Playbook](manual-testing-playbook/manual-testing-playbook.md)** - how each feature is checked by hand
- **[→ Release Notes](changelog/)** - one file per version

**Muesli itself**

- **[→ Muesli Repository](https://github.com/Muesli-HQ/muesli)** - the app, its releases and its issues
- **[→ Muesli CLI Reference](https://muesli.works/docs/cli/)** - every `muesli-cli` command, flag and output format
- **[→ Muesli Agent Guide](https://muesli.works/docs/agents/)** - how coding agents use the CLI

&nbsp;

---

From the [Muesli project README](https://github.com/Muesli-HQ/muesli):

<p align="center">
  <img src="https://raw.githubusercontent.com/Muesli-HQ/muesli/main/assets/muesli-readme-og.jpg" alt="Muesli - Speech that is free, Speech that is yours" width="900" />
</p>

<h1 align="center">Muesli</h1>

<p align="center">
<a href="https://trendshift.io/repositories/25442?utm_source=repository-badge&amp;utm_medium=badge&amp;utm_campaign=badge-repository-25442" target="_blank" rel="noopener noreferrer"><img src="https://trendshift.io/api/badge/repositories/25442" alt="Muesli-HQ%2Fmuesli | Trendshift" width="250" height="55"/></a>
</p>

<p align="center">
  <strong>Local-by-default dictation & meeting transcription for macOS</strong><br>
  On-device speech-to-text by default · Optional OpenAI or OpenRouter dictation · Privacy by default
</p>

<p align="center">
  <a href="https://github.com/Muesli-HQ/muesli/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License" /></a>
  <a href="https://buymeacoffee.com/phequals7"><img src="https://img.shields.io/badge/Buy%20Me%20A%20Coffee-support-yellow?logo=buymeacoffee&logoColor=white" alt="Buy Me A Coffee" /></a>
  <img src="https://img.shields.io/badge/platform-macOS%2014.2%2B-lightgrey?logo=apple" alt="macOS 14.2+" />
  <img src="https://img.shields.io/badge/Apple%20Silicon-optimized-green" alt="Apple Silicon" />
</p>

<p align="center">
  <a href="https://chatgpt.com/plugins/plugins_6abe2bb24af081919ea718e221cfdafa">Get the muesli plugin for ChatGPT and Codex</a> · <a href="https://muesli.works/blog/muesli-chatgpt-codex-plugin/">Setup guide</a>
</p>
