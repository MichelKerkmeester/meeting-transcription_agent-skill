---
title: "Muesli Recaps and Action Items"
description: "How to write the daily and weekly recap, roll up open action items, and answer questions across meetings from Muesli data, without Time Turner."
trigger_phrases:
  - "daily recap"
  - "weekly recap"
  - "open action items"
  - "what did we decide"
importance_tier: important
contextType: implementation
version: 1.0.0.0
---

# Muesli Recaps and Action Items

The recap the operator chose instead of Muesli's Time Turner recap. It reads meeting data only; nothing captures the screen.

---

## 1. OVERVIEW

### Purpose

Turns a day or a week of meetings into a short, decision-first recap, and keeps the operator's action items in one list.

### When to Use

"Daily recap", "recap yesterday", "weekly recap", "what's open for me", "what did the strategy person and I decide about X", "prepare me for my next meeting with Y".

---

## 2. GATHER

| Request | Command |
|---|---|
| Daily recap (default: yesterday on a weekday morning, today after 17:00) | `python3 -I scripts/collect_meetings.py --from D --to D` |
| Weekly recap (Monday to the asked day) | `python3 -I scripts/collect_meetings.py --from MON --to D` |
| Open action items | `python3 -I scripts/collect_meetings.py --from D1 --to D2 --open-actions` |
| One person or folder | add `--person NAME` or `--folder NAME` |
| A topic across meetings | `muesli-cli history sample --from ISO --until ISO --sources meetings --query TOPIC`, then `python3 -I scripts/collect_meetings.py --full` for the days of the hits |

Read the transcript through `muesli-cli meetings get ID` only when the notes do not answer the question. Quote it, never paraphrase it as a decision.

---

## 3. WRITE

Daily recap, in this order:

1. **Headline**: one sentence on what the day settled.
2. **Decisions**: one line each, with the owner and the meeting it came from.
3. **Action items for Michel**: from every `- [ ]` line owned by Michel, then the ones he is waiting on.
4. **Per meeting**: two lines each (title, time, folder; the gist).
5. **Loose ends**: questions left open, conflicting statements between meetings.

Weekly recap: the same, grouped by folder, with a closing line on what carries into next week.

Rules:
- Everything comes from the notes or the transcript. When a meeting has no notes, say so; do not invent them.
- Names are first names, as in the notes.
- Keep it in the chat. Write a recap into Muesli or a file only when the operator asks, and say where.

---

## 4. ACTION ITEMS

Muesli keeps action items inside each meeting's notes; there is no separate task list. The collector marks items from the operator's written notes with `(written notes)`. "Done" means the operator said so:

- An item in the summary: read `formattedNotes` from `muesli-cli meetings get ID`, tick that one line, and write the whole document back with `muesli-cli meetings update-notes` (see [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) §2).
- An item in the written notes: `update-notes` cannot reach it. Ask the operator to tick it in the app, or change `manual_notes` per [`data-model.md`](./data-model.md) with Muesli closed.

Say which meeting changed.
