---
title: "MUE-232 -- Live speaker names"
description: "This scenario checks Live speaker names for MUE-232: a remote live caption carries the provisional name of a person whose voice is known while the meeting records, and the saved transcript keeps a label of its own."
version: 1.0.0.0
---

# MUE-232 -- Live speaker names

---

## 1. OVERVIEW

This scenario checks the provisional name on a remote caption of the **Live** tab. A fixture voice played through the Mac's speakers stands in for the far end of a call, and the app names it after the person whose confirmed voice sample it matches. It matters because a live name is a guess for the eye only. It must show while the meeting runs, and the transcript the meeting keeps must carry a label of its own.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- **Remember voices** is on before you import the fixture audio file. An import keeps a voice sample only while that switch is on.
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- Microphone and System Audio access is granted to muesli in System Settings.
- A fixture audio file of the fixture script exists, with part A read by one person and part B read by another, so the import shows two speaker labels.
- `Doctor Bramble` is a person in the library. Add the name with **Add people** in a meeting header, then **Add person** and **Enter a name…**, when the people picker does not list it.
- `Doctor Bramble` holds a confirmed voice sample of part B. Import the fixture audio file, open the new meeting and click **Transcript**. Then click the label of its part B lines, choose **Who is this…** and pick `Doctor Bramble` in its **Search people** field. Part B gives that label about 45 seconds of speech, well past the 10 seconds a sample needs.
- The part B fixture audio file is open in QuickTime Player, ready to play through the Mac's speakers.
- No meeting is recording.

- Feature ID: MUE-232
- Feature Name: Live speaker names
- Scenario Objective: A remote caption in the **Live** tab shows `Doctor Bramble (provisional)` while the meeting records, and the saved transcript carries no provisional marking.
- Exact Prompt: `I want to see the name of a person I know on the live captions while my meeting records.`

### Exact Command Sequence

1. Open **Settings** and choose **Meetings**.
2. In the **Transcription** section, note the state of **Show live speaker names** and **Remember voices**, then turn both on.
3. Click **Meetings** in the sidebar, then start a meeting with **Quick Note**.
4. Click **Live** in the meeting header and keep the tab in view.
5. Play the part B fixture audio file through the Mac's speakers.
6. Read part A of the fixture script aloud at a normal pace while part B plays.
7. Rest the pointer on a remote caption that carries a name.
8. Click **Stop** when both parts end.
9. Wait for the status to read **Completed**, then click **Transcript**.

### Expected Signals

- Step 2: both switches are on.
- Step 3: a meeting opens and its header shows a red dot beside a running timer.
- Step 4: the tab shows the caption list, and **Waiting for speech…** until the first caption arrives.
- Step 5: part B is audible from the Mac's speakers.
- Step 6: captions arrive. The lines you read carry **You**, and the played-back lines carry **Others** at first, then their label changes to `Doctor Bramble (provisional)` in front of the time of day.
- Step 7: the help text reads **Live guess. The saved transcript is named after the meeting ends.**
- Step 8: the status shows **Processing** while the meeting is saved.
- Step 9: the status reads **Completed**, the remote lines carry a label of their own and no line carries `(provisional)`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a remote caption in the **Live** tab shows `Doctor Bramble (provisional)` while the meeting records, every line you read stays **You**, and the saved transcript carries no `(provisional)` marking.
- FAIL when no remote caption carries a name while both switches are on and the person holds a confirmed sample, or a line you read carries a name, or the saved transcript shows `(provisional)`.

### Failure Triage

1. Check **Show live speaker names** and **Remember voices** in **Settings** under **Meetings**, in the **Transcription** section. With **Remember voices** off no live name can show, and with **Show live speaker names** off every remote caption stays **Others**.
2. Check the speech length. A played-back voice needs about 8 seconds in the running meeting before it counts as one voice, and a confirmed sample needs at least 10 seconds of the label it was taken from.
3. Check the confirmed sample. Open the imported fixture meeting, click **Transcript** and check that the name sits on the label of the lines that start `The budget first`. Then click **People** in the sidebar and choose `Doctor Bramble` under **Voices** to see the sample listed.
4. A live name is a judgement of the voice model against a sample. When the name is wrong or missing, check that part B played from the Mac's speakers and not from headphones, because only system audio reaches a remote caption.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the imported fixture audio file shows one speaker label only, so no part B label can be confirmed for `Doctor Bramble`.
- Undo: set **Show live speaker names** and **Remember voices** back to the states you noted. Open the live fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. Repeat on the imported fixture meeting, which drops its confirmed sample with it. Then click **People** in the sidebar, choose `Doctor Bramble` under **Voices** and remove a sample that is still stored with the trash button whose help text reads **Delete this sample**, then **Delete sample**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/live-speaker-names.md`](../../feature-catalog/meeting-recording/live-speaker-names.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-232
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/live-speaker-names.md`
