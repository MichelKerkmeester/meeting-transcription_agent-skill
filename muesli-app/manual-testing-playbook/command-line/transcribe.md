---
title: "MUE-186 -- Transcribe an audio file"
description: "This scenario checks Transcribe an audio file for MUE-186: a local audio file becomes plain text, JSON and a Markdown file and can be saved as a meeting."
version: 1.0.0.0
---

# MUE-186 -- Transcribe an audio file

---

## 1. OVERVIEW

This scenario checks that the command turns the fixture audio file into a transcript in three output forms and that the save flag adds the transcript to the library as an imported meeting. It matters because a person can transcribe a call they already recorded without opening the app. The command also accepts the MLX speech models `granite-speech-4.1` and `voxtral-mini`, which need the MLX shader library.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- The Muesli sidebar is expanded.
- The **Meetings** view is not filtered to a folder.
- `muesli-cli` runs in Terminal.
- The fixture script is recorded outside Muesli and saved as `lantern-orchard.m4a` on the Desktop.
- **Parakeet Unified** is downloaded on the **Models** page.
- No meeting titled `Lantern Orchard CLI import` is in the library.

- Feature ID: MUE-186
- Feature Name: Transcribe an audio file
- Scenario Objective: The default call prints the transcript, while the JSON call reports the model and a saved meeting id and the Markdown call writes a file with the transcript.
- Exact Prompt: `I want to turn a recording I already made into text without opening the app.`

### Exact Command Sequence

1. Open Terminal.
2. Run `muesli-cli transcribe ~/Desktop/lantern-orchard.m4a`.
3. Run `muesli-cli transcribe ~/Desktop/lantern-orchard.m4a --format json --save-meeting --title "Lantern Orchard CLI import"`.
4. Click **Meetings** in Muesli and open the meeting titled `Lantern Orchard CLI import`.
5. Click **Transcript** above the text.
6. Run `muesli-cli meetings list --limit 50`.
7. Run `muesli-cli transcribe ~/Desktop/lantern-orchard.m4a --format markdown --output ~/Desktop/lantern-orchard.md --title "Lantern Orchard CLI import"`.
8. Open `lantern-orchard.md` on the Desktop in a text editor.

### Expected Signals

- Step 2: exit status 0 and the output ends with a block of speech that includes `lantern`.
- Step 3: exit status 0, `data.model` is `parakeet-unified` and `data.savedMeetingID` is a whole number.
- Step 4: the **Meetings** list holds a row with the title `Lantern Orchard CLI import`.
- Step 5: the **Transcript** view shows the fixture speech with `lantern`.
- Step 6: exit status 0 and the row titled `Lantern Orchard CLI import` carries `CLI Audio Import` as `selectedTemplateName`.
- Step 7: exit status 0 and the file `lantern-orchard.md` exists on the Desktop.
- Step 8: the file starts with `# Lantern Orchard CLI import` and holds a `## Raw Transcript` section.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the plain text call prints the fixture speech and the JSON call reports the `parakeet-unified` model and a saved meeting id. The meeting must appear in **Meetings** with speech in its **Transcript** view and the `meetings list` output must name `CLI Audio Import` for it. The Markdown file must hold the transcript.
- FAIL when the text call prints no speech or the JSON call reports a different model or no saved meeting. It also fails when the meeting is absent from **Meetings**, its **Transcript** view is empty, the list output names a different template or the Markdown file is missing or empty.

### Failure Triage

1. Play `lantern-orchard.m4a` and confirm the fixture speech is audible.
2. Run `muesli-cli info` and confirm `databaseExists` is `true`.
3. On the **Models** page confirm **Parakeet Unified** shows **Downloaded** or **Active**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture audio file is not on the Desktop.
- Undo: Move `lantern-orchard.md` to the Trash. In **Meetings**, hover the `Lantern Orchard CLI import` row, click the trash button whose help text reads **Delete meeting** and click **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/transcribe.md`](../../feature-catalog/command-line/transcribe.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-186
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/transcribe.md`
