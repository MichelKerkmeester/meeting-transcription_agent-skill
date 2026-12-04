---
title: "Muesli Meetings Changelog"
description: "Release notes for the sk-muesli-meetings skill, one file per version."
trigger_phrases:
  - "muesli meetings changelog"
  - "sk-muesli-meetings release notes"
---

# Changelog

> Release notes for the `sk-muesli-meetings` skill, one file per version.

---

## 1. OVERVIEW

Each release gets one file named after its version, such as `v1.1.2.0.md`. The files follow the compact format of `sk-create-changelog` in the Skilled repository: a short summary, a list of changes and an upgrade note.

---

## 2. CONTENTS

| File | Release |
| --- | --- |
| [`v1.0.0.0.md`](./v1.0.0.0.md) | The first release: system map, filing rules, guarded move, recaps, templates and status check |
| [`v1.1.0.0.md`](./v1.1.0.0.md) | The feature catalog, with a playbook scenario for every feature |
| [`v1.1.1.0.md`](./v1.1.1.0.md) | The skill moves to the folder root, and status gets its own route |
| [`v1.1.2.0.md`](./v1.1.2.0.md) | The CLI reference, the improvement workflows, the vocabulary helper and the filing hook |
| [`v1.1.3.0.md`](./v1.1.3.0.md) | The notes export tree, the export move in the hook and the re-transcribe route |

---

## 3. USAGE

Add a file for each release. Keep the frontmatter block, a short summary, `What's New at a Glance` and `Upgrade`. Check the shape from the Skilled repository root:

```bash
python3 .skilled/skills/sk-doc/sk-create-changelog/scripts/check_changelog_shape.py "<path to this folder>"/*.md
```

Expected output: one `PASS` line per file and `fail=0` in the summary.

---

## 4. RELATED RESOURCES

| Resource | What it is |
| --- | --- |
| [`../README.md`](../README.md) | The front page |
| [Skilled](https://github.com/MichelKerkmeester/skilled-agent-harness_spec-driven-loops) | The framework whose changelog standard these files follow |
