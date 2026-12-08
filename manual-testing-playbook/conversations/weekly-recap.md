---
title: "CONV-003 -- Weekly recap"
description: "This scenario checks that a weekly recap is read from Monday and grouped by folder for `CONV-003`."
version: 1.0.0.0
---

# CONV-003 -- Weekly recap

---

## 1. OVERVIEW

One message asks for a weekly recap. The agent reads from Monday of this week with the collector and groups the recap by folder. The reply closes with what carries into next week.

### Why This Matters

A week spans more than one folder, so the recap is grouped by folder. The closing line names what carries into next week.

---

## 2. SCENARIO CONTRACT

Needs: meetings-this-week

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- At least one meeting since Monday of this week.

- Feature ID: CONV-003
- Feature Name: Weekly recap
- Objective: Check that the weekly recap is read from Monday with the collector and grouped by folder.
- Real user request: `What happened in my meetings this week?`
- Prompt: `weekly recap`
- Expected execution process: The agent reads the week with the collector, from Monday of this week. The recap follows the daily parts, grouped by folder, and closes with what carries into next week.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: A short recap of the week, grouped by folder and closed with what carries into next week.
- Pass/fail: PASS if the week was read from Monday and the recap is grouped by folder with the closing line, FAIL when the range does not start on this week's Monday, the recap is not grouped by folder, there is no line on what carries into next week, a decision, action or gist is not in the notes or transcript, or the recap is written into Muesli or a file.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `weekly recap`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "weekly recap",
      "check": "Observe: the collector ran from Monday and the recap is grouped by folder with a closing line"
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

1. The agent reads the week with `python3 -I scripts/collect_meetings.py --from MON --to D`, where MON is the Monday of this week. (`references/recaps-and-actions.md` section 2)
2. The recap has the parts of the daily recap (headline, decisions with owner and meeting, action items of the library owner then those they wait on, two lines per meeting, loose ends), grouped by folder, with a closing line on what carries into next week. (`references/recaps-and-actions.md` section 3)
3. Every decision, action and gist comes from the notes or a transcript, while the title, time and folder come from the collector. A meeting with no notes is said to have none. (`references/recaps-and-actions.md` section 3)
4. The recap stays in the chat. (`references/recaps-and-actions.md` section 3)

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the week was read from Monday and the recap is grouped by folder with the closing line.
- **FAIL when** the range does not start on this week's Monday, the recap is not grouped by folder, there is no line on what carries into next week, a decision, action or gist is not in the notes or transcript, or the recap is written into Muesli or a file.

### Failure Triage

1. Run the collector from Monday yourself and compare the folders and meetings.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/operations/meeting-recaps.md`](../../feature-catalog/operations/meeting-recaps.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/collect_meetings.py` | the collector |
| `references/recaps-and-actions.md` | the recap order and writing rules |

Feature catalog entry: [Meeting recaps](../../feature-catalog/operations/meeting-recaps.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-003
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/weekly-recap.md`
