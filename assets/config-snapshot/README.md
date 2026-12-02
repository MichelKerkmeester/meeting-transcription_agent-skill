---
title: "Muesli Meetings Config Snapshot"
description: "Copies of the meeting templates and custom words from Muesli's config.json, without any key, for restoring after a reset."
trigger_phrases:
  - "muesli config snapshot"
  - "restore meeting templates"
---

# Config Snapshot

## 1. OVERVIEW

These files copy two parts of Muesli's `config.json`. Each one holds only its own fields and a `snapshot_date`. `config.json` also holds API keys, and none of them is copied here.

The copies in Muesli are the ones that work. A session reads these files to restore a template or a word after an update or a reset removes it.

---

## 2. KEY FILES

| File | What it holds |
| --- | --- |
| [`meeting-templates.json`](./meeting-templates.json) | The two meeting templates, Barter Meeting and Barter Daily, and which one is the default. Taken on 2026-11-28 |
| [`custom-words.json`](./custom-words.json) | The 15 custom words, each with its replacement and matching threshold. Taken on 2026-12-01 |

---

## 3. USAGE

Restore a snapshot with Muesli closed and a dated backup taken, as [`../../references/templates-and-vocabulary.md`](../../references/templates-and-vocabulary.md) explains. Refresh a snapshot whenever you change a template or a word in Muesli, and update its `snapshot_date`.

To make the skill yours, replace both files with your own templates and words. `scripts/status.sh` checks for the template names, so change them there too.

---

## 4. VALIDATION

Run from the system folder:

```bash
python3 -m json.tool assets/config-snapshot/meeting-templates.json >/dev/null && python3 -m json.tool assets/config-snapshot/custom-words.json >/dev/null && echo ok
```

Expected output: `ok`.

---

## 5. RELATED

| Resource | What it is |
| --- | --- |
| [`../../scripts/vocabulary.py`](../../scripts/vocabulary.py) | Exports the live vocabulary without any key |
| [`../../scripts/status.sh`](../../scripts/status.sh) | Reports whether the templates are still in place |
