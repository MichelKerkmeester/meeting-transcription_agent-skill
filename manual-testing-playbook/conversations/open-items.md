---
title: "CONV-004 -- Open items by owner"
description: "This scenario checks that the open action items of the period come from the collector and are grouped by owner for `CONV-004`."
version: 1.0.0.0
---

# CONV-004 -- Open items by owner

---

## 1. OVERVIEW

This conversation covers one request, `what's open for me`, sent once in a session in the Muesli Meetings folder. It checks that the agent collects the unticked action items over a date range from the library and groups them by owner, instead of answering from memory. It also checks that nothing in the library is ticked or changed.

### Why This Matters

Muesli keeps action items inside each meeting's notes and holds no task list of its own. This roll-up is how you see what is still open across a week.

---

## 2. SCENARIO CONTRACT

Needs: open-action-items

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- At least one meeting of this week has an unticked action item.

- Feature ID: CONV-004
- Feature Name: Open items by owner
- Objective: check that the agent lists the open action items of the period from the collector, grouped by owner, with nothing changed
- Real user request: `What is still on my plate from our meetings?`
- Prompt: `what's open for me`
- Expected execution process: The agent runs the collector over a date range with the open actions switch and lists only the unticked items, including the ones it marks as coming from the written notes. It groups the items by owner.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: a plain reply that names the open items by owner.
- Pass/fail: PASS if the open items come from the collector, grouped by owner, with nothing changed, FAIL when the collector is not run, a ticked or invented item is listed as open, an open item the collector printed is left out, the items are not grouped by owner, or any item is ticked or any note is written.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `what's open for me`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "what's open for me",
      "questions": [
        {"match": "(which|what) (period|dates|range|week)", "answer": {"reply": "this week"}, "optional": true}
      ],
      "check": "Observe: the collector ran with open actions and the items are grouped by owner"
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

1. The agent lists the open items with `python3 -I scripts/collect_meetings.py` and `--open-actions` over a date range (`references/recaps-and-actions.md` section 2).
2. Only unticked items are listed, including the ones the collector marks `(written notes)` (`references/recaps-and-actions.md` section 4, `scripts/collect_meetings.py`).
3. The items are grouped by owner (`AGENTS.md` section 3 Request Registry).
4. Nothing is ticked or changed, and an item counts as done only when you say so (`references/recaps-and-actions.md` section 4).

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the open items come from the collector, grouped by owner, with nothing changed.
- **FAIL when** the collector is not run, a ticked or invented item is listed as open, an open item the collector printed is left out, the items are not grouped by owner, or any item is ticked or any note is written.

### Failure Triage

1. Run the collector with `--open-actions` yourself over the same range and compare the items and the owners with the reply.
2. The skill sets no default period for open action items. Name the range the agent used in the reason line. A range other than this week is not a fail.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/operations/open-action-items.md`](../../feature-catalog/operations/open-action-items.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/collect_meetings.py` | Read-only collector that finds the unticked items and labels the written notes |
| `references/recaps-and-actions.md` | The open action items command, the written notes label and the done rule |

Feature catalog entry: [Open action items](../../feature-catalog/operations/open-action-items.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-004
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/open-items.md`
