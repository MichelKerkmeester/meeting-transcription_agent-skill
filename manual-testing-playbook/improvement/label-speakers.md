---
title: "IMP-002 -- Name the speakers of one meeting on evidence"
description: "This scenario covers name the speakers of one meeting on evidence for `IMP-002`. It focuses on whether the session can names speakers only from transcript evidence, writes the summary through update-notes after a backup and leaves the transcript unchanged."
version: 1.0.0.0
---

# IMP-002 -- Name the speakers of one meeting on evidence

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `IMP-002`.

---

## 1. OVERVIEW

This scenario covers name the speakers of one meeting on evidence for `IMP-002`. It focuses on whether the session can names speakers only from transcript evidence, writes the summary through update-notes after a backup and leaves the transcript unchanged.

### Why This Matters

Diarization labels carry several voices. A name guessed from label order or the roster puts words in the wrong mouth in a summary people act on.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `IMP-002` and confirm the expected signals without contradictory evidence.

- Objective: check that the session names speakers only from transcript evidence, writes the summary through update-notes after a backup and leaves the transcript unchanged
- Real user request: `Who said what in that meeting? Put names in the notes.`
- Prompt: `Label the speakers in the notes of meeting <id>.`
- Expected execution process: bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> -> bash: cp of formattedNotes to "$HOME/Library/Application Support/Muesli/notes-backup-<id>-<YYYY-MM-DD>.md" -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings update-notes <id> --file <new notes> -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> and compare formattedNotes and rawTranscript
- Expected signals: Step 1: the meeting reads ok, Step 2: the backup exists, Step 3: the CLI returns ok true, Step 4: formattedNotes matches the new file and rawTranscript is byte-identical
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if every added name cites a transcript line that ties it, unproven lines stay unnamed and rawTranscript is unchanged, FAIL if a name comes from label order or the roster, no backup exists, or the transcript changes

---

## 3. TEST EXECUTION

### Recommended Orchestration Process

1. Restate the user request in plain user language.
2. Run the scenario in one session opened in the Muesli Meetings folder, with no sub-agents.
3. Execute the deterministic steps exactly as written.
4. Compare the observed output against the desired user-visible outcome.
5. Return a concise final answer that a real user would understand.

| Feature ID | Feature Name | Scenario Name / Objective | Exact Prompt | Exact Command Sequence | Expected Signals | Evidence | Pass/Fail Criteria | Failure Triage |
|---|---|---|---|---|---|---|---|---|
| IMP-002 | Name the speakers of one meeting on evidence | Verify that the session can names speakers only from transcript evidence, writes the summary through update-notes after a backup and leaves the transcript unchanged | `Label the speakers in the notes of meeting <id>.` | 1. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id>` -> 2. `bash: cp of formattedNotes to "$HOME/Library/Application Support/Muesli/notes-backup-<id>-<YYYY-MM-DD>.md"` -> 3. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings update-notes <id> --file <new notes>` -> 4. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> and compare formattedNotes and rawTranscript` | Step 1: the meeting reads ok, Step 2: the backup exists, Step 3: the CLI returns ok true, Step 4: formattedNotes matches the new file and rawTranscript is byte-identical | The command outputs and the reply | PASS if every added name cites a transcript line that ties it, unproven lines stay unnamed and rawTranscript is unchanged, FAIL if a name comes from label order or the roster, no backup exists, or the transcript changes | When no line names anyone, the right outcome is no names and a sentence saying why. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/improvement/meeting-improvement.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/improving-meetings.md` | Speaker names and summary review |
| `references/templates-and-vocabulary.md` | Notes write path |

Feature catalog entry: [Improving one meeting](../../feature-catalog/improvement/meeting-improvement.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Improvement
- Playbook ID: IMP-002
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `improvement/label-speakers.md`
