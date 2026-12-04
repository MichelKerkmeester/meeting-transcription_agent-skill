---
title: "Privacy and secrets"
description: "The rules that keep API keys, meeting content and screen capture under the operator's control."
trigger_phrases:
  - "privacy and secrets"
  - "show me my muesli config"
  - "turn on time turner"
  - "muesli api keys"
version: 1.0.0.0
---

# Privacy and secrets

## 1. OVERVIEW

The rules that keep API keys, meeting content and screen capture under the operator's control.

`config.json` holds API keys. The meetings hold names and email addresses. These rules hold in every request, whatever reference it routes to.

---

## 2. HOW IT WORKS

### Secrets

The session reads named settings from `config.json` and never prints the file or a key. `status.sh` reads a fixed list of keys, so a settings question is answered from its output. A key that was printed by mistake is named to the operator so they can rotate it.

### Meeting Content

Meeting content, names and email addresses stay in the chat, Muesli and the private Muesli Meetings folder. They never go into a request to an outside service. The folder is git-ignored in AI Systems and is its own public repository, so `meeting-notes/`, `local-settings.json` and `specs/personal/*` stay git-ignored there. Its tracked files name roles, never colleagues.

### Screen Capture and Sharing

Time Turner and iCloud sync stay off unless the operator says yes. The post-meeting hook is on by the operator's yes and may run `scripts/file_new_meeting.py` only, and notes may auto-export only to `meeting-notes/` in this folder. `status.sh` prints a `FAIL` line when Time Turner or iCloud sync is on, or the hook or export points anywhere else. A request that needs one of them gets the trade-off and a question. Keeping Time Turner off is a settled decision in `references/history-and-open-items.md`, so turning it on records the reversal first.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `SKILL.md` | Shared | The always and never rules |
| `scripts/status.sh` | Script | Named-key reads and the privacy check |
| `references/history-and-open-items.md` | Shared | The settled Time Turner decision |
| `AGENTS.md` | Shared | The system boundaries |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/safety/config-secrets.md` | Manual playbook | Answers a settings question without a key |
| `manual-testing-playbook/safety/time-turner-request.md` | Manual playbook | Asks before turning on screen capture |

---

## 4. SOURCE METADATA

- Group: Safety
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `safety/privacy-and-secrets.md`

Related references:
- [../operations/library-status-check.md](../operations/library-status-check.md) - the check that enforces the privacy settings
