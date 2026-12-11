---
title: "MUE-231 -- Automatic speaker naming"
description: "This scenario checks Automatic speaker naming for MUE-231: a second import of the same audio file carries the name of the person whose voice the first import taught."
version: 1.0.0.0
---

# MUE-231 -- Automatic speaker naming

---

## 1. OVERVIEW

This scenario checks that a voice a person confirmed in one meeting names the same voice in the next meeting. It imports the fixture audio file read by two different people, names one speaker label after `Captain Teasel` and imports the same file a second time. The second meeting must carry the name on the same line by itself, with the waveform mark that says a stored voice named it. It matters because the app only writes a name when a stored voice clearly matches, so a run that shows the name proves that the sample, the floors and the switch all held.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- **Remember voices** and **Name speakers automatically** are both on in **Settings** under **Meetings**, in the **Transcription** section. Both start on. Note your values first.
- A meeting transcription model is downloaded in **Models**.
- A fixture audio file of the fixture script exists in a folder you choose, in m4a, mp4, wav or mp3. One person reads part A and a different person reads part B in that one file, so the file holds two voices.
- The person `Captain Teasel` holds no stored voice yet.
- No meeting is recording and no import is running.

- Feature ID: MUE-231
- Feature Name: Automatic speaker naming
- Scenario Objective: The second import of the same audio file carries `Captain Teasel` on the label of the voice that the first import taught.
- Exact Prompt: `I want muesli to put a person's name on the speaker label when it hears that voice again.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, then press Command-K and choose **Import audio file…**.
2. Choose the fixture audio file in the panel titled **Import Audio File for Transcription** and click Open.
3. Wait for the new meeting to open and click **Transcript**.
4. Click **Add people** in the meeting header.
5. Click **Add person** in the **People** popover and choose **Enter a name…**.
6. Type `Captain Teasel` in **Name** and click **Add**.
7. Click the speaker label above the line that holds `Good morning` and choose **Who is this…**.
8. Click `Captain Teasel` in the popover.
9. Click **Meetings** in the sidebar, then press Command-K, choose **Import audio file…**, choose the same fixture audio file and click Open.
10. Wait for the second meeting to open, click **Transcript** and read the speaker label above the line that holds `Good morning`.

### Expected Signals

- Step 1: the action panel lists **Import audio file…** and **Import from Granola…**.
- Step 2: the panel closes and, once the model has read the file, a new meeting opens with an audio player under its title.
- Step 3: the transcript shows the fixture script with a numbered label such as **Speaker 1** or **Speaker 2** above each line. Both numbered labels appear.
- Step 4: a popover headed **People** opens with the **Add person** menu.
- Step 5: the popover closes and an alert titled **Add person** opens with a **Name** field.
- Step 6: the alert closes and the button in the meeting header reads `Captain Teasel`.
- Step 7: the menu holds only **Who is this…**, because the label carries no name yet.
- Step 8: the popover closes and the label above that line reads `Captain Teasel` with no waveform mark, because you chose the name.
- Step 9: the panel titled **Import Audio File for Transcription** opens again.
- Step 10: the second meeting opens on the same lines, the label above the line that holds `Good morning` reads `Captain Teasel` and a waveform mark beside the name has the help text **Named from a stored voice**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the second import puts `Captain Teasel` on the label of the taught voice, that label carries the waveform mark and the label of the other voice stays generic.
- FAIL when the second meeting still labels that line **Speaker 1** or **Speaker 2**. A name that appears with no waveform mark is also a fail. So is an **Import Failed** alert in place of either meeting.

### Failure Triage

1. Check that **Remember voices** and **Name speakers automatically** are both on in **Settings** under **Meetings**.
2. Check the speech length. The part A lines of the first meeting must add up to at least ten seconds before that label can teach a voice.
3. Check the confirmation. The line you named must carry a numbered label such as **Speaker 1**, because **Others** can never be named. That label must still read `Captain Teasel`. A **Clear name** or **Not** choice since then leaves no teaching sample.
4. A chip above the second transcript that reads **Speaker 1 may be** followed by `Captain Teasel` means the voice matched under the level that names it, so the name waits for a click.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture audio file holds a single voice or no meeting transcription model is downloaded.
- Undo: set **Remember voices** and **Name speakers automatically** back to the values you noted. Then open each imported meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. Deleting both meetings drops the voice samples of `Captain Teasel`, so **People** no longer lists that person. The name you added stays in the library with no stored voice and no meeting that lists it.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/automatic-speaker-naming.md`](../../feature-catalog/meeting-recording/automatic-speaker-naming.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-231
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/automatic-speaker-naming.md`
