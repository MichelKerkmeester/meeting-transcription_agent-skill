---
title: "MUE-234 -- Speaker name suggestions"
description: "This scenario checks Speaker name suggestions for MUE-234: a name the voice matcher is not sure about waits as a chip above the transcript until the runner accepts or rejects it."
version: 1.0.0.0
---

# MUE-234 -- Speaker name suggestions

---

## 1. OVERVIEW

This scenario checks the chips that offer a name for a meeting speaker. A first imported file teaches the two fixture voices. A second imported file of the same two voices holds a waiting name for each of them. The runner accepts one name and rejects the other. It matters because the app should ask before it calls a person by name. A rejected name must also never reach the transcript.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- A fixture audio file of the fixture script exists in a folder you choose and it plays with speech. Its part A is read by one person and its part B is read by another.
- `Captain Teasel` and `Doctor Bramble` are in **People**. Add both with **Add people** in a meeting header if they are missing.
- **Remember voices** is **On** in Settings under **Meetings**. It is **On** by default.
- No meeting is recording and no model download is running.

- Feature ID: MUE-234
- Feature Name: Speaker name suggestions
- Scenario Objective: A second import of the same two voices shows one waiting name per voice, the accepted name replaces that label in the transcript and the rejected name leaves its label generic.
- Exact Prompt: `I want muesli to offer a name for a speaker it thinks it knows instead of naming them without asking.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, click **Meetings** at the top of the Settings window and set **Name speakers automatically** to **Off**. Note the value you had first.
2. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**.
3. In the panel titled **Import Audio File for Transcription**, choose the fixture audio file and click Open. When the new meeting opens, click **Transcript**.
4. Click the label at the top of a part A line and choose **Who is this…**, then type `Teasel` in **Search people** and choose `Captain Teasel`.
5. Click the label at the top of a part B line and choose **Who is this…**, then type `Bramble` in **Search people** and choose `Doctor Bramble`.
6. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**.
7. In the panel titled **Import Audio File for Transcription**, choose the same fixture audio file and click Open. When the new meeting opens, click **Transcript**.
8. Click the checkmark whose help text reads **Use this name** in the chip that names `Captain Teasel`.
9. Click the xmark whose help text reads **Not this person** in the chip that names `Doctor Bramble`.
10. Read the labels of the transcript lines and the row above them.

### Expected Signals

- Step 1: the switch on the **Name speakers automatically** row is off and the switch on the **Remember voices** row stays on.
- Step 2: the action panel lists **Import audio file…**.
- Step 3: the panel closes, **Meetings** shows a **Preparing transcription** banner and the new meeting opens with the fixture script in its transcript. Every line carries a time and a label. The part A lines and the part B lines carry different labels such as **Speaker 1** and **Speaker 2**.
- Step 4: the popover reads **Who is Speaker 1?** for a **Speaker 1** line, with a **Search people** field and a **Cancel** button. After you choose, the part A lines show `Captain Teasel` in place of their label.
- Step 5: the part B lines show `Doctor Bramble` in place of their label.
- Step 6: the action panel lists **Import audio file…**.
- Step 7: the new meeting opens with its status reading **Completed**, **Transcript** selected and a row of chips above the transcript. One chip reads **Speaker 1 may be Captain Teasel** and one reads **Speaker 2 may be Doctor Bramble**, each with a checkmark and an xmark. The number is the label of the lines that reader spoke, so a file that opens with part B shows the two names the other way round.
- Step 8: the chip that named `Captain Teasel` goes, the part A lines that read **Speaker 1** before the click now read `Captain Teasel` and no message appears under the chips.
- Step 9: the chip that named `Doctor Bramble` goes and the part B lines still show a generic label such as **Speaker 2**.
- Step 10: the part A lines show `Captain Teasel`, the part B lines show their generic label and no line shows `Doctor Bramble`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the second meeting holds one waiting chip for each taught voice, the accepted name replaces the label of that reader's lines and the rejected name leaves its label generic.
- FAIL when no chip waits above the transcript of the second meeting or the accepted name does not replace its label or the rejected name still reaches the transcript.

### Failure Triage

1. Check the **Remember voices** row in **Settings** under **Meetings**. With it off the app stores no voice and no name can wait.
2. Check the fixture audio file holds both parts, each reader speaks for at least ten seconds across the file and the two voices differ. A label needs enough speech to teach a voice and to match it.
3. Reopen the first meeting. Both labels must still show `Captain Teasel` and `Doctor Bramble`, because a name that did not save teaches no voice for the second import.
4. Check that the app was not updated between the two imports. A stored voice is compared with a new voice only when the same voice model made both prints.
5. A match is a judgement of the model. If one chip is missing while the other waits, that voice fell under the floor or too close to the other voice. Import the file again after reading the parts with the two readers further apart.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture audio file with two readers is ready or no meeting transcription model is downloaded.
- Undo: set **Name speakers automatically** back to the value you noted. Click **People** in the sidebar, click the `Captain Teasel` row under **Voices**, click **Forget this voice** and confirm **Forget voice**, then do the same for `Doctor Bramble`. Then open each of the two imported meetings, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/speaker-name-suggestions.md`](../../feature-catalog/meetings-library/speaker-name-suggestions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-234
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/speaker-name-suggestions.md`
