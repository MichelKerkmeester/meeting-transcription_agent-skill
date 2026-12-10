---
title: "Clear a speaker name"
description: "The speakers clear command removes the name from a speaker label of one meeting, and the label's voice print stops teaching. It is the undo of assign and rename."
trigger_phrases:
  - "clear a speaker name"
  - "muesli-cli speakers clear"
  - "remove a speaker name"
  - "undo a speaker assign"
version: 1.0.0.0
---

# Clear a speaker name (muesli-cli speakers clear)

## 1. OVERVIEW

The speakers clear command removes the name from a speaker label of one meeting, and the label's voice print stops teaching. It is the undo of `speakers assign` and `speakers rename`.

An agent uses it to take back a name, or runs it as the `undo` line that an assign or an accept printed. The label then reads its generic `Speaker N` again.

---

## 2. HOW IT WORKS

The caller passes the meeting ID and `--label`, and may pass `--route` and `--dry-run`. The command takes no `--person`. The checks are those of the other write commands: the meeting, a numbered speaker label the meeting has and a `--route` of `system`, `microphone` or `mixed`, which defaults to the route the label has.

`changed` is `true` when the label shows a name or a suggestion, and `false` otherwise, and then nothing is written. `SpeakerAssignmentService.clear` calls `clearSpeakerName`, which in one transaction removes the applied name of the label on every route and the suggestions of the label on the chosen route, and turns a confirmed voice print of the label back to unconfirmed, so the next match cannot put the name back from it. The store waits up to 5 seconds for a lock another connection holds. After the write the command posts `com.muesli.speakerNamesChanged`, which the running app relays to its open views.

When the label had a name, `undo` is `muesli-cli speakers assign <id> --label '<label>' --person <previous id>`, which locks and confirms the name again. When the label held only a suggestion, the suggestion is gone and the payload carries no `undo`. With `--dry-run` the command prints `before` and the predicted empty `after` and writes and posts nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 486: SpeakersClearCommand declares the command, its label and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 173: write decides whether the label changes and prints the assign that puts a cleared name back |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 94: clear removes the name of one label |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 743: clearSpeakerName removes the names, unconfirms the print and runs as one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that clear removes the name and stops the print teaching, that clearing an unnamed label changes nothing and that the printed undo of an assign returns the label to how it was |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-clear.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-assign.md](speakers-assign.md) - Names a label, the command this one undoes
- [speakers-rename.md](speakers-rename.md) - Changes the person on a named label
