---
title: "MUE-185 -- Read model terms"
description: "This scenario checks Read model terms for MUE-185: the MedASR terms and the prohibited use policy print and the last line gives the command that records acceptance."
version: 1.0.0.0
---

# MUE-185 -- Read model terms

---

## 1. OVERVIEW

This scenario checks that the command prints the full MedASR terms and the prohibited use policy and ends with the exact command that records acceptance. It matters because a person reads these terms before deciding to use the model.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed.
- `muesli-cli` runs in Terminal.

- Feature ID: MUE-185
- Feature Name: Read model terms
- Scenario Objective: The read call prints the terms and the policy and ends with the accept hint, and a model name other than medasr is refused.
- Exact Prompt: `I want to read the MedASR terms in my terminal before I decide whether to use that model.`

### Exact Command Sequence

1. Open Terminal.
2. Run `muesli-cli model-terms medasr`.
3. Scroll to the end of the output.
4. Run `muesli-cli model-terms parakeet-unified`.

### Expected Signals

- Step 2: exit status 0, the output starts with `MedASR model terms` and includes `HAI-DEF Prohibited Use Policy`.
- Step 3: the last line reads `To accept: muesli-cli model-terms medasr --accept`.
- Step 4: exit status 4 and `error.message` reads `Terms are available for medasr.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the terms and the policy print in full and the last line gives the accept command. Another model name must also be refused.
- FAIL when the terms or the policy are missing or the last line does not give the accept command. A model name other than medasr that is accepted also fails.

### Failure Triage

1. Run `muesli-cli model-terms medasr` again and confirm the output is plain text, not a JSON envelope.
2. Confirm the CLI comes from the build under test, because the terms are read from files that ship with the command.
3. Run `muesli-cli spec` and confirm the `model-terms` entry exists.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the terminal cannot find `muesli-cli`.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/model-terms.md`](../../feature-catalog/command-line/model-terms.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-185
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/model-terms.md`
