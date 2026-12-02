---
title: "Muesli Meetings References"
description: "The eight operating documents a session loads by topic to run the operator's Muesli library."
trigger_phrases:
  - "muesli meetings references"
  - "muesli operating docs"
---

# References

> The eight operating documents behind the `sk-muesli-meetings` skill, one per topic.

---

## 1. OVERVIEW

Each file covers one part of running the library. `ROUTER.md` picks which ones a request loads. `system-map.md` loads in every session, and `history-and-open-items.md` loads before any change.

---

## 2. CONTENTS

| File | What it covers |
| --- | --- |
| [`system-map.md`](./system-map.md) | Where Muesli keeps meetings, notes, audio and settings, what the CLI can do and which changes need the app closed |
| [`filing.md`](./filing.md) | Which folder each kind of meeting belongs in, the standing rules, the safe move and the post-meeting hook |
| [`recaps-and-actions.md`](./recaps-and-actions.md) | The daily and weekly recap, the open action items and questions across meetings, without Time Turner |
| [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) | Rewriting a meeting's notes, the two meeting templates and the custom vocabulary |
| [`improving-meetings.md`](./improving-meetings.md) | Checking a meeting, a corrected reading, model comparisons, speaker names on evidence and a summary review |
| [`cli-capabilities.md`](./cli-capabilities.md) | Every `muesli-cli` command, model and dictionary format, and whether this setup allows it |
| [`data-model.md`](./data-model.md) | The library's tables and fields for writes the CLI cannot do, and the write procedure |
| [`history-and-open-items.md`](./history-and-open-items.md) | The dated timeline, the operator's open items and the settled decisions |

---

## 3. USAGE

Change a reference in the same session that changes the library. Add a dated line to `history-and-open-items.md` for every change, as `SKILL.md` asks.

---

## 4. RELATED RESOURCES

| Resource | What it is |
| --- | --- |
| [`../ROUTER.md`](../ROUTER.md) | Maps each request to the references it loads |
| [`../SKILL.md`](../SKILL.md) | The workflow and rules these references serve |
| [`../scripts/README.md`](../scripts/README.md) | The scripts the references tell a session to run |
