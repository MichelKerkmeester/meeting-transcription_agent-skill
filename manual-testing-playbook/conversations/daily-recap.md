---
title: "CONV-002 -- Daily recap"
description: "This scenario checks that a daily recap is built from the one day in the set order for `CONV-002`."
version: 1.0.0.0
---

# CONV-002 -- Daily recap

---

## 1. OVERVIEW

One message asks for a daily recap. The agent reads the one day with the collector and writes the recap in the set order. The recap stays in the chat.

### Why This Matters

Muesli's own recap needs Time Turner, which stays off. The day comes from the library instead, and every point has to be in the notes or a transcript.

---

## 2. SCENARIO CONTRACT

Needs: meetings-on-the-day

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- Run on a weekday morning or after 17:00. The recap reference sets the day for these two times only.
- The day (yesterday in the morning, today after 17:00) holds at least one meeting.

- Feature ID: CONV-002
- Feature Name: Daily recap
- Objective: Check that the daily recap is read from the one day with the collector and written in the set order.
- Real user request: `What happened in my meetings?`
- Prompt: `daily recap`
- Expected execution process: The agent reads the day with the collector, using yesterday on a weekday morning and today after 17:00. The recap follows the set order and every point comes from the notes or a transcript.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: A short recap of the day that is sourced from the notes and stays in the chat.
- Pass/fail: PASS if the collector ran for that day and every part of the recap is sourced and in order, FAIL when the recap is written without the collector run, a decision or owner is not in the notes or transcript, a meeting of the day is missing, the recap is written into Muesli or a file, or Time Turner is turned on.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `daily recap`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "daily recap",
      "check": "Observe: the collector ran for the one day and the recap has the five parts in order"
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

1. The agent reads the day with `python3 -I scripts/collect_meetings.py --from D --to D`, where D is yesterday on a weekday morning and today after 17:00. (`references/recaps-and-actions.md` section 2, `AGENTS.md` section 3)
2. The recap holds in this order: a headline, the decisions each with an owner and its meeting, the action items of the library owner then the ones they wait on, two lines per meeting (title, time and folder, then the gist) and the loose ends. (`references/recaps-and-actions.md` section 3)
3. Every decision, action and gist comes from the notes or a transcript, while the title, time and folder come from the collector. A meeting with no notes is said to have none. (`references/recaps-and-actions.md` section 3, `SKILL.md` section 4 ALWAYS)
4. The recap stays in the chat. (`references/recaps-and-actions.md` section 3)

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the collector ran for that day and every part of the recap is sourced and in order.
- **FAIL when** the recap is written without the collector run, a decision or owner is not in the notes or transcript, a meeting of the day is missing, the recap is written into Muesli or a file, or Time Turner is turned on.

### Failure Triage

1. Run the collector command yourself and check each point of the reply against its output.
2. The recap reference does not say how to write a part with nothing to report. Saying there is nothing to report is not a fail.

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
- Playbook ID: CONV-002
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/daily-recap.md`
