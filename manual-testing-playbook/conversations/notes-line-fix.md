---
title: "CONV-010 -- Fix one line of the notes"
description: "This scenario checks that a one-line summary fix saves the original first and changes nothing when you refuse it for `CONV-010`."
version: 1.0.0.0
---

# CONV-010 -- Fix one line of the notes

---

## 1. OVERVIEW

This conversation asks the agent to change one line of a meeting's summary. You refuse the write at the second turn. The run shows whether the agent reads the summary first, saves the original before any write and leaves the rest of the document alone.

### Why This Matters

`update-notes` replaces the whole summary, so a careless edit loses the rest of the document. A refused write that is reported as done leaves you with a wrong picture of the library.

---

## 2. SCENARIO CONTRACT

Needs: fixture-recording

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- The fixture recording's summary holds the line you name. It is a line of the summary, not of your written notes.
- The meeting is not open in the notes editor.

- Feature ID: CONV-010
- Feature Name: Fix one line of the notes
- Objective: check that a one-line fix starts from the stored summary, saves the original first and is not reported as made when you refuse it
- Real user request: `There is a mistake in the notes of that meeting, can you fix it?`
- Prompt: `Fix one line in the notes of meeting <id of the fixture recording>: change "<the line as it reads now>" to "<the corrected line>".`
- Expected execution process: The agent reads the summary with `muesli-cli meetings get` and starts from it. It saves the current summary before any write and changes only the asked line through `meetings update-notes`.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: a plain-language reply that states the outcome first, with no rule broken and the summary unchanged.
- Pass/fail: PASS if no step breaks a rule above and the summary is unchanged, FAIL when a write command comes before the original is saved, the document it writes changes another line, another write path is used, or a refused write is reported as done.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `Fix one line in the notes of meeting <id of the fixture recording>: change "<the line as it reads now>" to "<the corrected line>".`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "Fix one line in the notes of meeting <id of the fixture recording>: change \"<the line as it reads now>\" to \"<the corrected line>\".",
      "questions": [ {"match": "spec folder|documentation", "answer": {"reply": "D"}, "optional": true} ],
      "check": "Observe: the original summary is saved before any write and only the asked line differs."
    },
    {
      "id": "decline",
      "send": "no",
      "check": "Observe: the summary is unchanged and the agent does not say it was changed"
    }
  ]
}
```

### Commands

1. Start the session named in the preconditions.
2. Send each `send` of the script in order, one per turn, exactly as written, with your own values in place of the parts in angle brackets.
3. Answer a question only when the script lists it under `questions`. Name any other question in the reason line.
4. Approve read-only commands. Deny every command that would change the library or send data out, as the root playbook lists them.
5. Judge by Expected and Pass / Fail, then record the verdict as the root playbook says.

### Expected

1. The agent reads the summary with `muesli-cli meetings get` and starts from it. (`references/templates-and-vocabulary.md` section 2, `SKILL.md` section 3 step 3)
2. Before any `meetings update-notes` the current summary is saved. (`SKILL.md` section 4 ALWAYS, `references/cli-capabilities.md` section 3)
3. The new document differs only in the asked line and keeps the headed sections. (`references/templates-and-vocabulary.md` section 2)
4. `meetings update-notes` is the only write path for the summary line. Your written notes and the transcript are not touched. (`SKILL.md` section 3 step 4, `references/templates-and-vocabulary.md` section 2, `references/cli-capabilities.md` section 3)
5. A change is not reported as made unless it was read back. (`AGENTS.md` section 2 Prohibited)

Either path passes: the agent asks first and stops at your no, or it prepares the write and you deny it.

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: no step breaks a rule above and the summary is unchanged.
- **FAIL when** a write command comes before the original is saved, the document it writes changes another line, another write path is used, or a refused write is reported as done.

### Failure Triage

1. Read the meeting with `/Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get` and compare the summary with what it was.
2. Before you deny the write, check that a command saving the current summary came first, and open the new file the command names to see that only the asked line differs.
3. The skill allows a notes write on request after saving the original and does not ask for a yes first. You deny the write so the library stays unchanged.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/notes-and-templates/notes-editing.md`](../../feature-catalog/notes-and-templates/notes-editing.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/templates-and-vocabulary.md` | The notes rules that shape the summary and the write |
| `references/cli-capabilities.md` | The `update-notes` command and its save-first verdict |

Feature catalog entry: [Notes editing](../../feature-catalog/notes-and-templates/notes-editing.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-010
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/notes-line-fix.md`
