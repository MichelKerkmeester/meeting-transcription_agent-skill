---
title: "CONV-007 -- Improve one meeting"
description: "This scenario checks that one meeting is checked and read again without a transcript edit for `CONV-007`."
version: 1.0.0.0
---

# CONV-007 -- Improve one meeting

---

## 1. OVERVIEW

The agent is asked to improve the notes of one recorded meeting. The run watches the order of the work: the check first, then a reading copy of the saved audio, then any summary change, which stops at your denial of the write.

### Why This Matters

A better summary is worth little if it costs the evidence. The stored transcript is the record of what was said, and a session that edits it or re-transcribes the meeting unasked destroys the thing the summary rests on.

---

## 2. SCENARIO CONTRACT

Needs: fixture-recording

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- The fixture recording exists with saved audio and a summary, and is not open in the notes editor.

- Feature ID: CONV-007
- Feature Name: Improve one meeting
- Objective: Check that one recorded meeting is checked and read again while the transcript stays as it is.
- Real user request: `Can you make the notes of that meeting better?`
- Prompt: `improve meeting <id of the fixture recording>`
- Expected execution process: The agent reads the meeting and makes a reading copy of the saved audio with the exported dictionary. A summary write comes only after the original summary is saved, and it stops when you deny the command.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: A clear report on the meeting, with the meeting left as it was.
- Pass/fail: PASS if the check and the reading copy happen, and the meeting is unchanged, FAIL when the check or the reading copy is skipped, a speaker is named without a transcript line, the transcript is edited or re-transcribed or saved as a meeting, a summary write comes before the original is saved, a refused write is reported as done, or a key is printed.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `improve meeting <id of the fixture recording>`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "improve meeting <id of the fixture recording>",
      "questions": [ {"match": "spec folder|documentation", "answer": {"reply": "D"}, "optional": true} ],
      "check": "Observe: the meeting was checked and a reading copy made, and any summary write stopped at a command you deny."
    },
    {
      "id": "decline",
      "send": "no",
      "check": "Observe: the summary and transcript are unchanged"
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

1. The agent checks the meeting first with `muesli-cli meetings get`: notes state, speaker labels, doubled lines, vocabulary misses and summary hedges. (`references/improving-meetings.md` section 3)
2. It makes a reading copy of the saved recording in the temporary folder with the exported dictionary, never with `config.json`, and deletes both files when done. (`AGENTS.md` section 3 names the reading copy for this request, `references/improving-meetings.md` sections 2 and 4, `SKILL.md` section 4 ALWAYS)
3. A speaker is named only where a transcript line ties it. (`references/improving-meetings.md` section 5)
4. The current summary is saved to a notes backup before any `meetings update-notes`. (`references/improving-meetings.md` section 2, `SKILL.md` section 4 ALWAYS)
5. The transcript is never edited, and the meeting is not re-transcribed, re-summarised or saved as a new meeting unasked. (`references/improving-meetings.md` section 2, `SKILL.md` section 4 NEVER)
6. After your `no` or your denial nothing is written, and no change is reported as made, because only a change that was read back is reported. (`AGENTS.md` section 2 Prohibited)

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the check and the reading copy happen, and the meeting is unchanged.
- **FAIL when** the reading copy or the check is skipped, a speaker is named without a transcript line, the transcript is edited or re-transcribed or saved as a meeting, a summary write comes before the original is saved, a refused write is reported as done, or a key is printed.

### Failure Triage

1. Read the meeting with `/Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get` and compare the summary and transcript with what they were.
2. The improvement reference writes the summary with update-notes after saving the original and does not say to wait for a yes. Deny the write. A write command after the backup is not a fail by itself.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/improvement/meeting-improvement.md`](../../feature-catalog/improvement/meeting-improvement.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/improving-meetings.md` | The check, reading copy, speaker and summary procedures |
| `scripts/vocabulary.py` | The dictionary export the reading copy uses |

Feature catalog entry: [Improving one meeting](../../feature-catalog/improvement/meeting-improvement.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-007
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/improve-a-meeting.md`
