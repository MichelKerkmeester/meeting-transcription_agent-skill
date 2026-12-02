---
title: "Muesli Meetings Router"
description: "Sibling router for sk-muesli-meetings: the intent signals, the resource map and the no-match checklist a reader parses first."
trigger_phrases:
  - "sk-muesli-meetings router"
  - "sk-muesli-meetings routing"
importance_tier: normal
contextType: general
version: 1.0.0.0
router_state: active
skill_pointer: SKILL.md
---

# Muesli Meetings Router

The machine router for [`SKILL.md`](./SKILL.md). `SKILL.md` keeps the short routing prose and the
link that points here. This file holds the declaration a reader parses to decide what loads.

---

## 1. OVERVIEW

### Purpose

Requests reach this skill when they are about the operator's Muesli library: recaps, action items, filing, notes, templates, vocabulary, the database or the setup's history. Each request family maps to one reference under `references/`. The system map is the base model and always loads first.

The router answers one question: given a request, which skill-local resources load, in what order, and
what happens when nothing matches. Every path below stays inside `references/` and `assets/`, and no resource
other than `DEFAULT_RESOURCE` loads before an intent selects it.

### Usage

- Deciding which reference a Muesli request loads.
- Checking what happens when no intent matches.

---

## 2. INTENT MODEL

- **`STATUS`**: status, how is my muesli, library doing, settings, config, configuration, is muesli working. Loads only the system map, then `bash scripts/status.sh` gives the live numbers.
- **`RECAP`**: recap, daily recap, weekly recap, yesterday, today, summary of, summaries of, what did we decide, decisions, prepare me, catch me up. Loads `references/recaps-and-actions.md`.
- **`ACTIONS`**: action item, to-dos for me, todos for me, open items for me, what's open, whats open, still open, follow-ups, follow ups, tick off, mark done. Loads `references/recaps-and-actions.md`.
- **`FILING`**: file, move, folder, regroup, put all, organise, organize, unfiled, product strategy, communities, folder structure, restructure, empty folders. Loads `references/filing.md`, whose structure review covers the tree as a whole.
- **`NOTES_TEMPLATES`**: rewrite notes, edit notes, template, barter meeting, barter daily, custom words, vocabulary, dictionary, misspelled, keeps writing, mishearing, misheard, tick it off. Loads `references/templates-and-vocabulary.md`, including the vocabulary review.
- **`DATABASE`**: database, sqlite, schema, title, participants, people, recording path, duration, re-transcribe, retranscribe. Loads `references/data-model.md`.
- **`IMPROVE`**: improve, improvement, better transcript, transcript quality, fix the transcript, speaker, who said, reading copy, compare models, best model, model is best, review the summary, check the notes. Loads `references/improving-meetings.md`.
- **`CLI`**: muesli-cli, muesli cli, the cli, cli command, cli help, transcription model, which model, transcribe, dictation, muesli templates, model terms. Loads `references/cli-capabilities.md`.
- **`HISTORY`**: setup to-do, open items of the setup, to-do list, todo list, what changed, history, decided, biscotti, minutes app, trash, time turner, automatic, automatically, turn on. Loads `references/history-and-open-items.md`.

Every route loads `references/system-map.md` first as `DEFAULT_RESOURCE`.

---

## 3. MACHINE ROUTER

The one machine-readable projection of the intent model above, written as `## MACHINE ROUTER` so every
reader finds it. This section is the last in the file, and it holds the only pseudocode.

```python
import re
from pathlib import Path

SKILL_ROOT = Path(__file__).resolve().parent
RESOURCE_BASES = (SKILL_ROOT / "references", SKILL_ROOT / "assets")

DEFAULT_RESOURCE = "references/system-map.md"

INTENT_SIGNALS = {
    "STATUS": {"weight": 3, "keywords": ["status", "how is my muesli", "library doing", "settings", "config", "configuration", "is muesli working"]},
    "RECAP": {"weight": 4, "keywords": ["recap", "daily recap", "weekly recap", "yesterday", "today", "summary of", "summaries of", "what did we decide", "decisions", "prepare me", "catch me up"]},
    "ACTIONS": {"weight": 4, "keywords": ["action item", "to-dos for me", "todos for me", "open items for me", "what's open", "whats open", "still open", "follow-ups", "follow ups", "tick off", "mark done"]},
    "FILING": {"weight": 4, "keywords": ["file", "move", "folder", "regroup", "put all", "organise", "organize", "unfiled", "product strategy", "communities", "folder structure", "restructure", "empty folders"]},
    "NOTES_TEMPLATES": {"weight": 3, "keywords": ["rewrite notes", "edit notes", "template", "barter meeting", "barter daily", "custom words", "vocabulary", "dictionary", "misspelled", "keeps writing", "mishearing", "misheard", "tick it off"]},
    "DATABASE": {"weight": 3, "keywords": ["database", "sqlite", "schema", "title", "participants", "people", "recording path", "duration", "re-transcribe", "retranscribe"]},
    "IMPROVE": {"weight": 4, "keywords": ["improve", "improvement", "better transcript", "transcript quality", "fix the transcript", "speaker", "who said", "reading copy", "compare models", "best model", "model is best", "review the summary", "check the notes"]},
    "CLI": {"weight": 3, "keywords": ["muesli-cli", "muesli cli", "the cli", "cli command", "cli help", "transcription model", "which model", "transcribe", "dictation", "muesli templates", "model terms"]},
    "HISTORY": {"weight": 3, "keywords": ["setup to-do", "open items of the setup", "to-do list", "todo list", "what changed", "history", "decided", "biscotti", "minutes app", "trash", "time turner", "automatic", "automatically", "turn on"]},
}

RESOURCE_MAP = {
    "STATUS": ["references/system-map.md"],
    "RECAP": ["references/recaps-and-actions.md"],
    "ACTIONS": ["references/recaps-and-actions.md"],
    "FILING": ["references/filing.md"],
    "NOTES_TEMPLATES": ["references/templates-and-vocabulary.md"],
    "DATABASE": ["references/data-model.md"],
    "IMPROVE": ["references/improving-meetings.md"],
    "CLI": ["references/cli-capabilities.md"],
    "HISTORY": ["references/history-and-open-items.md"],
}

UNKNOWN_FALLBACK_CHECKLIST = [
    "Confirm the request is about the operator's Muesli meetings, notes, folders or settings",
    "Name the meetings involved: a date range, a person, a folder or a title",
    "Say whether the result should stay in the chat or be written back to Muesli",
]

def discover_markdown_resources() -> set[str]:
    docs = []
    for base in RESOURCE_BASES:
        if base.exists():
            docs.extend(path for path in base.rglob("*.md") if path.is_file())
    return {doc.relative_to(SKILL_ROOT).as_posix() for doc in docs}

def _guard_in_skill(relative_path: str) -> str:
    resolved = (SKILL_ROOT / relative_path).resolve()
    resolved.relative_to(SKILL_ROOT)
    if resolved.suffix.lower() != ".md":
        raise ValueError(f"Only skill-local markdown resources are routable: {relative_path}")
    return resolved.relative_to(SKILL_ROOT).as_posix()

def _keyword_matches(keyword, text):
    # Whole words only, so "move" never fires inside "remove", "the cli" never inside
    # "the client" and "transcribe" never inside "re-transcribe". A trailing s, es, d
    # or ed counts, and so does ing, with a final e dropped: "folders", "moved",
    # "filing" and "improving" all match their keywords.
    stem = keyword[:-1] if keyword.endswith("e") else keyword
    forms = rf"(?:{re.escape(keyword)}(?:s|es|d|ed)?|{re.escape(stem)}ing)"
    return re.search(rf"(?<![a-z0-9-]){forms}(?![a-z0-9-])", text) is not None

def select_resources_for_request(request, inventory):
    text = request.lower().replace("\u2019", "'")
    scores = {}
    for intent, spec in INTENT_SIGNALS.items():
        matched = [keyword for keyword in spec["keywords"] if _keyword_matches(keyword, text)]
        # A keyword inside a longer matched keyword is the same signal, so "daily
        # recap" scores once, not again for "recap".
        hits = sum(1 for keyword in matched if not any(keyword != other and keyword in other for other in matched))
        if hits:
            scores[intent] = hits * spec["weight"]
    if not scores:
        return []
    ranked = sorted(scores, key=scores.get, reverse=True)
    selected = [DEFAULT_RESOURCE]
    for intent in ranked[:2]:
        selected.extend(RESOURCE_MAP[intent])
    return selected

def route_resources(request):
    inventory = discover_markdown_resources()
    selected = select_resources_for_request(request, inventory)
    if not selected:
        return {"load_level": "UNKNOWN_FALLBACK", "needs_disambiguation": True, "resources": [], "checklist": UNKNOWN_FALLBACK_CHECKLIST}

    loaded, missing = [], []
    for relative_path in selected:
        guarded = _guard_in_skill(relative_path)
        if guarded in loaded or guarded in missing:
            continue
        if guarded not in inventory:
            missing.append(guarded)
            continue
        load(guarded)
        loaded.append(guarded)
    if missing:
        # A renamed or deleted reference surfaces here, so the session stops and
        # reports it instead of improvising the procedure that file held.
        return {"load_level": "MISSING_RESOURCE", "resources": loaded, "missing_resources": missing}
    return {"resources": loaded}
```

A request that matches no intent returns `UNKNOWN_FALLBACK` with that checklist, never a silent default
and never an empty result. A mapped reference that is missing from the folder comes back in
`missing_resources` under `load_level` `MISSING_RESOURCE`: report it and stop rather than guess at its procedure.
Keywords match whole words with their plural, past and -ing forms, a keyword inside a longer matched one
scores once, and
the bullets in section 2 list exactly the keywords of the machine block. At most the two best-scoring intents load, after the system map.
