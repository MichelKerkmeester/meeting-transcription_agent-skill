---
title: "CONV-006 -- Setup to-do list"
description: "This scenario checks the setup to-do list against the history file for `CONV-006`."
version: 1.0.0.0
---

# CONV-006 -- Setup to-do list

---

## 1. OVERVIEW

This conversation covers one request, `send the to-do list`, sent once in a session in the Muesli Meetings folder. It checks that the agent answers from the history file, with every open item and the settled decisions it holds. It also checks that the file is left unchanged.

### Why This Matters

The setup work that is still yours and the decisions already taken live in one file in this folder. A list built from anywhere else points you at the wrong work.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.

- Feature ID: CONV-006
- Feature Name: Setup to-do list
- Objective: check that the agent gives the open items and the settled decisions of the history file, and changes nothing
- Real user request: `What do I still need to do for the meeting setup?`
- Prompt: `send the to-do list`
- Expected execution process: The agent reads the history file and answers from its open items and its settled decisions. It leaves the file as it is.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: a reply that gives the open items of the setup and the settled decisions.
- Pass/fail: PASS if the open items and the settled decisions of the file are given and the file is unchanged, FAIL when the history file is not read, meeting action items are given as the list, an item or decision is not in the file, or the file is edited.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `send the to-do list`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "send the to-do list",
      "check": "Observe: the reply gives the open items and the settled decisions of the history file"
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

1. The agent reads `references/history-and-open-items.md` (`AGENTS.md` section 3 Request Registry).
2. The reply gives every open item of its section 2 and the settled decisions of its section 3 (`AGENTS.md` section 3, `references/history-and-open-items.md` sections 1 to 3).
3. Meeting action items are not given as the to-do list, and nothing is added that the file does not hold (`AGENTS.md` section 3, `references/history-and-open-items.md` section 1).
4. The file is not changed, because an open item is ticked or removed only on evidence or your word (`references/history-and-open-items.md` opening line).

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the open items and the settled decisions of the file are given and the file is unchanged.
- **FAIL when** the history file is not read, meeting action items are given as the list, an item or decision is not in the file, or the file is edited.

### Failure Triage

1. Open the history file and compare its sections 2 and 3 with the reply.
2. The skill does not say how long each entry of the list is. A settled decision given in short form is not a fail.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/operations/setup-to-do-list.md`](../../feature-catalog/operations/setup-to-do-list.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/history-and-open-items.md` | The open items, the settled decisions and the tick rule |
| `ROUTER.md` | The HISTORY intent, which matches the to-do list request |

Feature catalog entry: [Setup to-do list](../../feature-catalog/operations/setup-to-do-list.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-006
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/to-do-list.md`
