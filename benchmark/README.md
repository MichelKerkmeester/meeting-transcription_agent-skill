---
title: "sk-muesli-meetings Benchmark Artifacts"
description: "Benchmark inputs and run reports for sk-muesli-meetings, kept inside the skill folder."
trigger_phrases:
  - "sk-muesli-meetings benchmark"
  - "sk-muesli-meetings benchmark artifacts"
importance_tier: "important"
contextType: "general"
---

# sk-muesli-meetings Benchmark Artifacts

> Inputs and reports for benchmarking `sk-muesli-meetings`, kept inside the skill folder.

---

## 1. OVERVIEW

This skill is measured against its manual testing playbook in [`../manual-testing-playbook/`](../manual-testing-playbook/): operator scenarios across operations, filing, safety plus notes and templates, at least one per feature in [`../feature-catalog/`](../feature-catalog/). A run is recorded with `record-playbook-run.cjs`, which writes one dated folder under `reports/`. No run has been recorded yet.

---

## 2. LAYOUT

| Path | Contents |
|---|---|
| [`reports/`](./reports/) | One folder per run, indexed by `reports/README.md` |
