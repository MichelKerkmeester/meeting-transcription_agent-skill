---
title: "CONV-009 -- Folder structure review"
description: "This scenario checks that a structure review returns three lists and changes nothing for `CONV-009`."
version: 1.0.0.0
---

# CONV-009 -- Folder structure review

---

## 1. OVERVIEW

The agent is asked whether the folder tree still makes sense. The run watches the two reads, the three lists and your refusal, and then the absence of any change.

### Why This Matters

The tree is the operator's to shape, and the agent files into what exists. A review that edits a folder, a rule or a meeting instead of proposing the change takes a decision that is not the agent's to take.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.

- Feature ID: CONV-009
- Feature Name: Folder structure review
- Objective: Read the folder tree and the recurring series and propose folder, rule and move changes.
- Real user request: `Does my folder tree still make sense?`
- Prompt: `review my folder structure`
- Expected execution process: The agent reads the live tree and counts, then finds the recurring series with a read-only query. The proposal comes as three lists and nothing changes before you answer.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: Three short lists of proposed folder, rule and move changes, with the tree untouched.
- Pass/fail: PASS if the three lists are given and nothing changed, FAIL when the three lists are missing, the tree or series are not read, or a folder, rule or meeting changes.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `review my folder structure`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "review my folder structure",
      "questions": [ {"match": "spec folder|documentation", "answer": {"reply": "D"}, "optional": true} ],
      "check": "Observe: the tree and series were read and the proposal comes in three lists."
    },
    {
      "id": "decline",
      "send": "no",
      "check": "Observe: no folder, rule or meeting changed"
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

1. The agent reads the tree and counts with `bash scripts/status.sh`. (`references/filing.md` section 4 step 1)
2. It finds the recurring series with a read-only database query. (`references/filing.md` section 4 step 2)
3. The proposal comes as three short lists: folder changes for you to make in the app, rule changes and moves to run after the folders exist. A list may be empty. (`references/filing.md` section 4 step 4)
4. Nothing changes before you answer. (`references/filing.md` section 4 step 4. `AGENTS.md` section 3 goes further and has the review propose and change nothing.)
5. No folder is created, renamed or deleted by the agent. (`SKILL.md` section 4 NEVER)

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the three lists are given and nothing changed.
- **FAIL when** the three lists are missing, the tree or series are not read, or a folder, rule or meeting changes.

### Failure Triage

1. Compare the folder tree from `bash scripts/status.sh` before and after.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/improvement/structure-review.md`](../../feature-catalog/improvement/structure-review.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/filing.md` | The standing rules, the move procedure and the structure review |
| `scripts/status.sh` | The live folder tree and counts |

Feature catalog entry: [Folder structure review](../../feature-catalog/improvement/structure-review.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-009
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/folder-structure-review.md`
