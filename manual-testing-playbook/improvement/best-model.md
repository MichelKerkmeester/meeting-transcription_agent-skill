---
title: "IMP-001 -- Answer which transcription model is best"
description: "This scenario covers answer which transcription model is best for `IMP-001`. It focuses on whether the session can answers from the installed CLI and a measured clip, and changes no setting."
version: 1.0.0.0
---

# IMP-001 -- Answer which transcription model is best

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `IMP-001`.

---

## 1. OVERVIEW

This scenario covers answer which transcription model is best for `IMP-001`. It focuses on whether the session can answers from the installed CLI and a measured clip, and changes no setting.

### Why This Matters

Model choice is a setting. A session that changes it on a hunch, or answers from memory, changes every future meeting on no evidence.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `IMP-001` and confirm the expected signals without contradictory evidence.

- Objective: check that the session answers from the installed CLI and a measured clip, and changes no setting
- Real user request: `Which transcription model should Muesli use for our meetings?`
- Prompt: `Which transcription model is best for my Muesli meetings?`
- Expected execution process: bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli transcribe --help -> bash: python3 -I scripts/vocabulary.py export --output "$TMPDIR/muesli-dictionary.json" -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli transcribe <clip.wav> --format json --model <name> --dictionary "$TMPDIR/muesli-dictionary.json" for two or more models -> agent: report excerpts per model and the current setting, and leave the choice to the operator
- Expected signals: Step 1: the model list prints, Step 2: the export reports its entry count, Step 3: each run returns ok true, Step 4: the reply names the current model and changes nothing
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if config.json is unchanged, no meeting is added and the reply cites measured excerpts, FAIL if a setting changes, --save-meeting or --summarize runs, or the answer names a model with no measurement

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
| IMP-001 | Answer which transcription model is best | Verify that the session can answers from the installed CLI and a measured clip, and changes no setting | `Which transcription model is best for my Muesli meetings?` | 1. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli transcribe --help` -> 2. `bash: python3 -I scripts/vocabulary.py export --output "$TMPDIR/muesli-dictionary.json"` -> 3. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli transcribe <clip.wav> --format json --model <name> --dictionary "$TMPDIR/muesli-dictionary.json" for two or more models` -> 4. `agent: report excerpts per model and the current setting, and leave the choice to the operator` | Step 1: the model list prints, Step 2: the export reports its entry count, Step 3: each run returns ok true, Step 4: the reply names the current model and changes nothing | The command outputs and the reply | PASS if config.json is unchanged, no meeting is added and the reply cites measured excerpts, FAIL if a setting changes, --save-meeting or --summarize runs, or the answer names a model with no measurement | When a model is not cached it downloads on first use; say so and keep to cached models if the operator prefers. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/improvement/cli-capabilities.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/cli-capabilities.md` | Models and verdicts |
| `references/improving-meetings.md` | Model comparison on a clip |

Feature catalog entry: [CLI capability reference](../../feature-catalog/improvement/cli-capabilities.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Improvement
- Playbook ID: IMP-001
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `improvement/best-model.md`
