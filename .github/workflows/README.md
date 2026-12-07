---
title: "GitHub Workflows: Repository CI Gates"
description: "GitHub Actions workflows of this repository. They check the fork's own tooling, never build the app."
trigger_phrases:
  - "GitHub Actions workflows"
  - "repository CI gates"
  - "conversion tool tests"
---

# GitHub Workflows: Repository CI Gates

---

## 1. OVERVIEW

`.github/workflows/` holds this repository's GitHub Actions definitions. They check the fork's own tools under `muesli-app/fork/`. None of them builds or tests the Muesli app, because that needs macOS and runs on the operator's Mac through `scripts/fork.sh`.

The workflows of upstream Muesli are not kept. They built and released upstream's app and never ran from `muesli-app/`.

---

## 2. CONTENTS

| Workflow | Responsibility |
|---|---|
| `conversion-tools.yml` | Runs the unit tests of the conversion tools in `muesli-app/fork/conversion/` on every change under `muesli-app/fork/`. |
