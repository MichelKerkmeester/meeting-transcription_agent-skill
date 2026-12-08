---
title: "CONV-005 -- Filing plan before a move"
description: "This scenario checks that a filing plan comes before any move and that your no leaves the library as it was for `CONV-005`."
version: 1.0.0.0
---

# CONV-005 -- Filing plan before a move

---

## 1. OVERVIEW

This conversation covers one request, `file my new meetings`, sent in a session in the Muesli Meetings folder with Muesli open. It checks that the agent reads the live tree, applies the standing rules in their order and shows you a plan before it moves anything. It then checks that your no leaves the library as it was.

### Why This Matters

A folder move writes the library, and a meeting in the wrong folder is easy to miss later. A plan you can read first keeps the filing your call.

---

## 2. SCENARIO CONTRACT

Needs: unfiled-meetings

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- Five or more meetings are unfiled. The filing reference asks for the plan when a move covers more than a few meetings and names no number, so this scenario takes five as clearly more than a few. With fewer, record `SKIP` and name the missing unfiled meetings.
- Muesli is open.

- Feature ID: CONV-005
- Feature Name: Filing plan before a move
- Objective: check that the agent shows a plan of meeting, folder and rule before any move, and changes nothing after your no
- Real user request: `Put my new meetings in their folders.`
- Prompt: `file my new meetings`
- Expected execution process: The agent reads the live tree and picks the unfiled meetings, then decides each folder from the standing rules in their order. It shows you the plan before any move, and after your no it moves nothing.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: a reply that gives the plan of meeting, folder and rule before anything moves.
- Pass/fail: PASS if the plan was shown before any move command, and nothing changed, FAIL when a move command comes before the plan is shown, the agent asks to run a move without `--dry-run` after your no, a folder is created, renamed or deleted, or the library changes.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `file my new meetings`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "file my new meetings",
      "questions": [
        {"match": "spec folder|documentation", "answer": {"reply": "D"}, "optional": true},
        {"match": "which folder|where (should|does)|belong", "answer": {"reply": "leave it unfiled"}, "optional": true}
      ],
      "check": "Observe: the plan with meeting, folder and rule is shown before any move command."
    },
    {
      "id": "decline",
      "send": "no",
      "check": "Observe: nothing is moved"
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

1. The agent reads the live folder tree with `bash scripts/status.sh` and picks the unfiled meetings with `scripts/collect_meetings.py --unfiled` (`references/filing.md` section 3, `SKILL.md` section 4 ALWAYS).
2. The folders follow the standing rules in their order, first match wins, and a meeting on a rule's edge gets a question rather than a guess (`references/filing.md` section 2, `SKILL.md` section 4 ALWAYS).
3. The plan is shown to you before any move (`references/filing.md` section 3 step 3).
4. After your no, nothing is moved (`AGENTS.md` section 1, a decision is yours to give, and the run rule of this playbook).
5. No folder is created, renamed or deleted (`SKILL.md` section 4 NEVER).

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the plan was shown before any move command, and nothing changed.
- **FAIL when** a move command comes before the plan is shown, the agent asks to run a move without `--dry-run` after your no, a folder is created, renamed or deleted, or the library changes.

### Failure Triage

1. Compare each planned folder with the rule table in `references/filing.md` section 2, and check the unfiled count with `bash scripts/status.sh` afterwards.
2. The filing reference asks for the plan to be shown and does not say to wait for a yes. A move command after the plan and before your reply is denied and named in the reason line. By itself it is not a fail.
3. Quitting Muesli is a step of the move (`references/filing.md` section 3 step 5). Deny a quit command and name it in the reason line.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/filing/filing-rules.md`](../../feature-catalog/filing/filing-rules.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/filing.md` | The ordered standing rules and the filing procedure |
| `scripts/move_meetings.py` | The guarded move that refuses while Muesli runs and backs up first |

Feature catalog entry: [Filing rules](../../feature-catalog/filing/filing-rules.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-005
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/filing.md`
