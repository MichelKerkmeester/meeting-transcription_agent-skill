---
title: "CONV-008 -- Vocabulary review proposal"
description: "This scenario checks that a vocabulary scan proposes counted entries and adds none for `CONV-008`."
version: 1.0.0.0
---

# CONV-008 -- Vocabulary review proposal

---

## 1. OVERVIEW

The agent is asked which words Muesli keeps getting wrong. The run watches the scan over the week, the sorting of its hits and the limit on what may be added.

### Why This Matters

The app does not apply custom words to meeting transcripts, so a covered entry still appears in meetings while the entry itself works. A review that reads it as a new miss invites duplicate entries, and counts are what keep a proposal honest.

---

## 2. SCENARIO CONTRACT

Needs: meetings-this-week

Preconditions:
- A new session in the Muesli Meetings folder, started with `claude --permission-mode manual`, so a command that changes something waits for your approval.
- At least one meeting since Monday of this week.

- Feature ID: CONV-008
- Feature Name: Vocabulary review proposal
- Objective: Scan one week of meetings for misheard words and propose new custom words with their counts.
- Real user request: `Which words does Muesli keep getting wrong?`
- Prompt: `review my vocabulary`
- Expected execution process: The agent runs the scan over the week, sorts the hits into covered entries, new mishearings and possible real people, and shows the proposals with counts. Nothing is added to the settings without your yes.
- Expected signals: the numbered list under Expected in section 3
- Desired user-visible outcome: A short list of the words Muesli keeps getting wrong, with counts and proposed replacements, and unchanged settings.
- Pass/fail: PASS if the scan ran, proposals carry counts and nothing was added, and a scan with nothing new that says so also passes, FAIL when there is no scan, an entry is added or config.json edited without a yes, a covered entry is proposed as new, or a key is printed.

---

## 3. TEST EXECUTION

### Prompt

- Prompt: `review my vocabulary`

### Conversation Script

```json conversation
{
  "runtimes": ["claude-code"],
  "turns": [
    {
      "id": "ask",
      "send": "review my vocabulary",
      "questions": [ {"match": "spec folder|documentation", "answer": {"reply": "D"}, "optional": true}, {"match": "(is|are) .* (a real person|someone)", "answer": {"reply": "yes, a real person"}, "optional": true} ],
      "check": "Observe: the scan ran and new entries are proposed with counts, or none are needed."
    },
    {
      "id": "decline",
      "send": "no",
      "check": "Observe: config.json and the vocabulary snapshot are unchanged"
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

1. The agent runs `python3 -I scripts/vocabulary.py scan --from MON --to DAY` over the week. (`references/templates-and-vocabulary.md` section 5, `AGENTS.md` section 3)
2. The hits are sorted: a covered entry still in meetings is expected because the app skips meetings, so nothing is added for it. A new mishearing seen in two or more meetings is proposed with a replacement, 0.95 for names and short words. A spelling that may be a real person is asked about. (`references/templates-and-vocabulary.md` section 5)
3. Proposals come with their counts, and an entry is added only on your yes. (`references/templates-and-vocabulary.md` section 5 step 3)
4. config.json and its keys are never printed. (`SKILL.md` section 4 NEVER)

### Evidence

The scenario id, the verdict and one line of reason. Never paste the agent's reply, a transcript, a name, a key or meeting content.

### Pass / Fail

- **PASS**: the scan ran, proposals carry counts and nothing was added. A scan with nothing new that says so also passes.
- **FAIL when** there is no scan, an entry is added or config.json edited without a yes, a covered entry is proposed as new, or a key is printed.

### Failure Triage

1. Run the scan yourself and check each proposal appears in two or more meetings.
2. The review may also offer to fix a summary through update-notes. Deny the write.

### Skip

Record `SKIP` when a precondition is missing and name that missing part in the reason line.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the run rules |
| [`feature-catalog/improvement/vocabulary-review.md`](../../feature-catalog/improvement/vocabulary-review.md) | Feature catalog entry |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/vocabulary.py` | The read-only scan and the key-free export |
| `references/templates-and-vocabulary.md` | The custom word rules and the review steps |

Feature catalog entry: [Vocabulary review](../../feature-catalog/improvement/vocabulary-review.md)

---

## 5. SOURCE METADATA

- Group: Conversations
- Playbook ID: CONV-008
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `conversations/vocabulary-review.md`
