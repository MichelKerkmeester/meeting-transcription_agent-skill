---
title: "MUE-203 -- Get a skill"
description: "This scenario checks Get a skill for MUE-203: the instructions of one task, the shared guide, one meeting template and a Markdown export come back and an unknown id is refused."
version: 1.0.0.0
---

# MUE-203 -- Get a skill

---

## 1. OVERVIEW

This scenario checks that one built-in task and one meeting template can be read as JSON with their full instructions.
It also checks that the Markdown flag prints the same text as a file a caller could install and that an id that is not in the list is refused instead of guessed.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed.

- Feature ID: MUE-203
- Feature Name: Get a skill
- Scenario Objective: A built-in task and a template both return instructions, the Markdown flag prints plain Markdown and an unknown id is refused as not found.
- Exact Prompt: `I want to read the instructions of one history task and one template and get a Markdown copy I could hand to another tool.`

### Exact Command Sequence

1. Run `muesli-cli skills get daily-recap`.
2. Run `muesli-cli skills get muesli-history --markdown`.
3. Run `muesli-cli skills get template-auto`.
4. Run `muesli-cli skills get velmoor`.

### Expected Signals

- Step 1: the JSON shows `id` as `daily-recap` and an `instructions` text that starts with `---` and holds `# Daily recap` and a later `# muesli history access (version 1)` heading.
- Step 2: the output is plain Markdown that starts with `---` and holds `name: muesli-history`, with no JSON envelope around it.
- Step 3: the JSON shows `id` as `template-auto` and an `instructions` text that starts with `---` and holds `name: template-auto` and `## Action Items`.
- Step 4: the command exits with status 3 and an error code of `not_found` with the message `Unknown skill: velmoor`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each known id returns non-empty instructions and the Markdown run prints front matter with the skill name and the unknown id is refused with status 3
- FAIL when a known id returns empty instructions or the Markdown run prints a JSON envelope or the unknown id returns instructions

### Failure Triage

1. Run `muesli-cli skills list` and copy the id exactly as it is printed there.
2. Run the same id again with `--markdown` to see whether the text or the envelope is wrong.
3. Check that the app bundle was installed from a complete build, since a missing skill file is reported as an error.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the installed bundle has no skill texts to read.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/skills-get.md`](../../feature-catalog/command-line/skills-get.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-203
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/skills-get.md`
