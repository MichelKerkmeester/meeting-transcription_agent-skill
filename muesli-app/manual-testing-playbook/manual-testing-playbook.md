---
title: "Muesli App: Manual Testing Playbook"
description: "Hand-run scenarios for the Muesli app: the run rules, the invented fixtures and an index of one scenario per feature of the catalog."
version: 1.0.0.0
---

# Muesli App: Manual Testing Playbook

This playbook checks the installed Muesli app by hand. It holds one scenario for each entry of the [feature catalog](../feature-catalog/feature-catalog.md). This root file holds the run rules, the fixtures and the index. Each scenario file holds the preconditions, the steps, the expected signals and the pass or fail rule.

### Result persistence

<!-- MANUAL_PLAYBOOK_RESULT_PERSISTENCE_CONTRACT -->
A scenario run is complete only after its `PASS`, `FAIL` or `SKIP` outcome and its reason are saved under `benchmark/reports/<YYYY-MM-DD>--muesli-app--<variant>/` at the repository root. Write one `verdicts.csv` per run folder with the header `scenario_id,verdict,reason,evidence`. Write the file by hand, since the playbook recorder script does not write to that folder.

A record holds the scenario id, the verdict and one line of reason. It holds no transcript, no note text, no name and no key.

---

## 1. OVERVIEW

A scenario starts from a request a person would make. You follow its steps in the app, or with one `muesli-cli` command, and judge what you see. A scenario passes only when every expected signal shows.

Each scenario states what it needs in its `Needs:` line:

| Value | What you need |
|---|---|
| `none` | Only the installed app |
| `recording` | A recording of your own, made from the fixtures below |
| `calendar-event` | The fixture calendar event |
| `network-backend` | A transcription, summary or chat backend that is reached over the network and set up in Muesli |
| `api-key` | A key for a hosted service, which may cost money |
| `model-download` | A model download, which takes disk space and time |
| `permission` | A macOS permission that the preconditions name |

---

## 2. GLOBAL PRECONDITIONS

1. Muesli is installed in the Applications folder and open.
2. Command line steps use the tool inside the app: `/Applications/Muesli.app/Contents/MacOS/muesli-cli`. Where a step says `muesli-cli`, run that file.
3. Scenarios use only the fixtures below. Never use a meeting, a dictation or a word that is already yours.
4. A step is an action in the app or one `muesli-cli` command. No step reads or writes the app's files by hand. The one exception is a setup step that makes a new temporary folder with `mktemp -d` and writes only inside it, because a scenario that needs a broken or empty settings file must never use the real one.
5. A scenario that changes or deletes something does it to its own fixture data and ends with an undo line when one exists. Read the preconditions and the undo line before the first step.
6. Note the value of a setting before you change it, and set it back when the scenario ends.
7. A meeting recording needs both Microphone and System Audio access, shown under **Settings**, **General**, **Permissions**. The app does not start a meeting without them.
8. A feature that you keep off, or a setting that the app offers no control for, ends in `SKIP` with that reason.
9. Where a step uses TextEdit, work in a new document of its own, so closing it without saving loses nothing of yours.

---

## 3. GLOBAL EVIDENCE REQUIREMENTS

- The verdict and one line of reason for each scenario run.
- For a `SKIP`, the blocker that stopped the run.
- Nothing from your library: no transcript, note text, name, address or key.

---

## 4. DETERMINISTIC COMMAND NOTATION

- A word in bold is a label you see in the app.
- Text in code format is something you type, or a command you run.
- Steps are numbered and run once, in order.

---

## 5. REVIEW PROTOCOL AND RELEASE READINESS

Scenario verdict:

- `PASS`: every expected signal shows and the pass rule holds.
- `FAIL`: an expected signal is missing, the app shows something that contradicts it, or a fail rule holds.
- `SKIP`: a named blocker stops the run, such as a missing key, a missing permission or a feature you keep off.

A feature has one scenario, so its verdict is the verdict of that scenario. Choose the set of scenarios before a run. A build passes the run when every scenario of the set has a verdict and none is `FAIL`. A scenario outside the set has no verdict.

A scenario that turns out to expect something the app does not do is a fault of the scenario or of the app. Record the run as `FAIL`, check the app code and the catalog entry, then fix the one that is wrong.

---

## 6. FIXTURES

Every person, project, product and number in this section is invented. Nothing here refers to a real meeting, company or colleague.

Scenarios use only what stands here. They never use a meeting that is already in the library.

### Fixture Words

- `Velmoor`: the invented product of the Lantern Orchard project. A transcription model often writes it as `vel more`.
- `Kestrelite`: the invented material of the orchard lanterns.
- `lantern`: the tag and the search word.

### Fixture Script

Read it aloud at a normal pace. It takes about 90 seconds. Part A is Captain Teasel, who plans the invented Lantern Orchard project. Part B is Doctor Bramble, who looks after its budget. One reader may read both parts. A scenario that needs a second speaker on the computer's own sound says so: record part B first as an audio file and play it through the Mac's speakers while you read part A.

> **A:** Good morning. This is the Lantern Orchard planning check-in. Today we cover the Velmoor lanterns, the budget and the opening evening.
>
> **B:** The budget first. We have four hundred and twenty tokens left for the Velmoor lanterns. The Kestrelite frames cost three hundred.
>
> **A:** Then we keep the Kestrelite frames and drop the painted glass. That is decided.
>
> **B:** Agreed. I will send the supplier the new order by Friday.
>
> **A:** Thank you. Next is the opening evening. I want the lanterns lit along the north path.
>
> **B:** The north path has no power. Can we move it to the south path?
>
> **A:** Yes, the south path works. I will redraw the walking map tomorrow.
>
> **B:** One open question remains. Who tells the volunteers about the new path?
>
> **A:** Nobody yet. We pick a person at the next check-in.
>
> **B:** Then my summary is short. We keep the Kestrelite frames, we move to the south path, I send the order and you redraw the map.
>
> **A:** Correct. That closes the Lantern Orchard check-in. Thank you.

### Fixture Recording

A fixture recording is a meeting you record in Muesli while you read the fixture script. When a scenario says to use the fixture recording, an earlier fixture recording that is still in the library also counts. It is a real entry in the library, so a post-meeting hook or an automatic export that you have turned on acts on it too. Delete it when your run is over.

### Fixture Audio File

A fixture audio file is the fixture script recorded outside Muesli, for example with Voice Memos or QuickTime Player, and saved as an audio file in a folder you choose. A scenario about recognising voices needs part A and part B read by two different people.

### Fixture Calendar Event

Create it in the calendar that Muesli reads:

- Title: `Lantern Orchard check-in`
- Start: five minutes after you create it. A scenario may name another start.
- Length: 15 minutes
- Invitees: none
- Video call link, in the location field: `https://meet.google.com/abc-defg-hij`

Delete the event when your run is over.

---

## 7. DICTATION (`MUE-001..MUE-019`)

### MUE-001 | Dictation hotkey

#### Description
A shortcut recorded on the Shortcuts page starts a take from another app, stops it on release and the typed delay stays saved.

#### Scenario Contract
Prompt: `I want to change my dictation shortcut and then use it in another app.`

Needs: recording, model-download, permission

Desired user-visible outcome: The new shortcut starts a take from TextEdit, the delay field keeps `400` and the sentence lands in the document.

#### Test Execution
> **Feature File:** [MUE-001](dictation/dictation-hotkey.md)
> **Catalog:** [dictation/dictation-hotkey.md](../feature-catalog/dictation/dictation-hotkey.md)

### MUE-002 | Hold to talk

#### Description
A held key records the spoken sentence and inserts it at the cursor on release. A quick tap inserts nothing.

#### Scenario Contract
Prompt: `I want to hold a key while I speak and see the sentence appear where my cursor is.`

Needs: recording, model-download, permission

Desired user-visible outcome: The sentence lands only after the key is released and the quick tap adds no text.

#### Test Execution
> **Feature File:** [MUE-002](dictation/push-to-talk.md)
> **Catalog:** [dictation/push-to-talk.md](../feature-catalog/dictation/push-to-talk.md)

### MUE-003 | Press to toggle

#### Description
A saved key combination records hands-free on one press, stops and inserts the sentence on the next press and Escape discards a take.

#### Scenario Contract
Prompt: `I want to press a key combination once to start dictating and press it again to stop.`

Needs: recording, model-download, permission

Desired user-visible outcome: One press records hands-free, the next press inserts the sentence and Escape discards the last take.

#### Test Execution
> **Feature File:** [MUE-003](dictation/press-to-toggle.md)
> **Catalog:** [dictation/press-to-toggle.md](../feature-catalog/dictation/press-to-toggle.md)

### MUE-004 | Double-tap dictation

#### Description
A double tap records hands-free, the next tap stops and inserts the sentence once and a double tap inserts nothing while the switch is off.

#### Scenario Contract
Prompt: `I want to tap my dictation key twice and keep talking without holding anything.`

Needs: recording, model-download, permission

Desired user-visible outcome: The double tap records hands-free, the next tap inserts the sentence once and a double tap inserts nothing with the switch off.

#### Test Execution
> **Feature File:** [MUE-004](dictation/double-tap-dictation.md)
> **Catalog:** [dictation/double-tap-dictation.md](../feature-catalog/dictation/double-tap-dictation.md)

### MUE-005 | Live streaming dictation

#### Description
A hands-free take with the streaming model types words at the cursor while the user speaks. The sentence stays once after the stop.

#### Scenario Contract
Prompt: `I want to see the words appear while I speak instead of waiting until I stop.`

Needs: recording, model-download, permission

Desired user-visible outcome: Words appear at the cursor while you are still speaking and the finished text stays once.

#### Test Execution
> **Feature File:** [MUE-005](dictation/streaming-dictation.md)
> **Catalog:** [dictation/streaming-dictation.md](../feature-catalog/dictation/streaming-dictation.md)

### MUE-006 | Watch text appear

#### Description
Committed words appear in TextEdit while the user speaks and the final transcript replaces them without duplicates.

#### Scenario Contract
Prompt: `I want to see words arrive while I speak so I know the dictation is working.`

Needs: recording, model-download, permission

Desired user-visible outcome: Words appear in the document before the take stops and the final transcript replaces them without duplicates.

#### Test Execution
> **Feature File:** [MUE-006](dictation/buffered-live-preview.md)
> **Catalog:** [dictation/buffered-live-preview.md](../feature-catalog/dictation/buffered-live-preview.md)

### MUE-007 | Insert dictated text

#### Description
The finished transcript lands at the cursor and the copied word is still on the clipboard afterwards.

#### Scenario Contract
Prompt: `I copied a word before dictating and I want my clipboard back after the sentence is inserted.`

Needs: recording, model-download, permission

Desired user-visible outcome: The transcript lands at the cursor and Command-V still pastes `lantern` afterwards.

#### Test Execution
> **Feature File:** [MUE-007](dictation/dictation-paste.md)
> **Catalog:** [dictation/dictation-paste.md](../feature-catalog/dictation/dictation-paste.md)

### MUE-008 | Custom paste shortcut

#### Description
A recorded Command and V chord replaces the automatic paste shortcut and a dictated word still lands in the document.

#### Scenario Contract
Prompt: `I want muesli to paste with a shortcut I record myself.`

Needs: model-download, permission

Desired user-visible outcome: The recorded chord shows as `⌘V` in the **Paste shortcut** row after the pop-up is reopened and the dictated word lands in the document.

#### Test Execution
> **Feature File:** [MUE-008](dictation/custom-paste-shortcut.md)
> **Catalog:** [dictation/custom-paste-shortcut.md](../feature-catalog/dictation/custom-paste-shortcut.md)

### MUE-009 | Floating recording indicator

#### Description
The floating pill appears at the chosen edge, shows the dictation state, cancels on a click and stays where it is dropped.

#### Scenario Contract
Prompt: `I want to stop or cancel a dictation from the little floating pill and keep it where I put it.`

Needs: model-download, permission

Desired user-visible outcome: The pill shows moving bars during a dictation, a click on the cross leaves the document unchanged, a later dictation pastes its word and the pill stays at the place you dropped it.

#### Test Execution
> **Feature File:** [MUE-009](dictation/floating-indicator.md)
> **Catalog:** [dictation/floating-indicator.md](../feature-catalog/dictation/floating-indicator.md)

### MUE-010 | Notch recording indicator

#### Description
The Notch card is selected and a dictation shows its state at the top of the screen until the text lands.

#### Scenario Contract
Prompt: `I want to see my dictation at the top of the screen, around the camera notch.`

Needs: model-download, permission

Desired user-visible outcome: The note replaces the three rows and a dictation shows **Listening** and then **Transcribing** at the top of the screen.

#### Test Execution
> **Feature File:** [MUE-010](dictation/notch-indicator.md)
> **Catalog:** [dictation/notch-indicator.md](../feature-catalog/dictation/notch-indicator.md)

### MUE-011 | Recording indicator style

#### Description
Each card takes the selection, the rows under the cards follow the choice and the saved place returns after Classic.

#### Scenario Contract
Prompt: `I want to compare the three recording indicator styles and pick the one I like.`

Needs: none

Desired user-visible outcome: Every card takes the filled circle, the rows follow the card and **Position** reads **Middle Right** again after **Classic**.

#### Test Execution
> **Feature File:** [MUE-011](dictation/indicator-style.md)
> **Catalog:** [dictation/indicator-style.md](../feature-catalog/dictation/indicator-style.md)

### MUE-012 | Pause media during dictation

#### Description
A playing track stops when the dictation starts and plays again when the dictation ends.

#### Scenario Contract
Prompt: `I want my music to pause while I dictate and come back afterwards.`

Needs: model-download, permission

Desired user-visible outcome: The track stops while the dictation records and plays again after the dictation ends.

#### Test Execution
> **Feature File:** [MUE-012](dictation/pause-media-during-dictation.md)
> **Catalog:** [dictation/pause-media-during-dictation.md](../feature-catalog/dictation/pause-media-during-dictation.md)

### MUE-013 | Mute system audio while dictating

#### Description
The Mac's output is silent for the dictation and the earlier level returns after the dictation ends.

#### Scenario Contract
Prompt: `I want the Mac to go quiet while I dictate and come back to its old volume afterwards.`

Needs: model-download, permission

Desired user-visible outcome: The Mac's speakers are silent for the length of the dictation and the earlier level returns after it ends.

#### Test Execution
> **Feature File:** [MUE-013](dictation/mute-system-audio.md)
> **Catalog:** [dictation/mute-system-audio.md](../feature-catalog/dictation/mute-system-audio.md)

### MUE-014 | App context for dictation

#### Description
With App context on, a dictation into TextEdit stores TextEdit and the line typed before the cursor as its app context.

#### Scenario Contract
Prompt: `I want muesli to use the text already on screen in the app I am dictating into.`

Needs: recording, model-download, permission

Desired user-visible outcome: The newest dictation holds the typed line in its app context and the **Screen OCR context** row stops asking for App context.

#### Test Execution
> **Feature File:** [MUE-014](dictation/app-context.md)
> **Catalog:** [dictation/app-context.md](../feature-catalog/dictation/app-context.md)

### MUE-015 | Dictations history

#### Description
One fixture take shows under **TODAY**, opens in full with Command-Y, copies on Return and leaves the list after **Delete dictation…**.

#### Scenario Contract
Prompt: `I want to find an earlier dictation in the list and read it again or remove it.`

Needs: recording, model-download, permission

Desired user-visible outcome: The take shows under **TODAY**, Command-Y shows it in full, Return shows **Copied** and **Delete** removes the row.

#### Test Execution
> **Feature File:** [MUE-015](dictation/dictations-history.md)
> **Catalog:** [dictation/dictations-history.md](../feature-catalog/dictation/dictations-history.md)

### MUE-016 | Failed dictation recovery

#### Description
A hosted take that fails without a local fallback is listed under **Recordings to recover** and removed again by **Discard recording**.

#### Scenario Contract
Prompt: `I want a failed dictation kept so I can retry it or throw the recording away.`

Needs: recording, network-backend, api-key, permission

Desired user-visible outcome: The failed take is kept, listed under **Recordings to recover** and removed by **Discard recording**.

#### Test Execution
> **Feature File:** [MUE-016](dictation/failed-dictations.md)
> **Catalog:** [dictation/failed-dictations.md](../feature-catalog/dictation/failed-dictations.md)

### MUE-017 | Hosted dictation fallback

#### Description
With Wi-Fi off, a hosted take is transcribed by the local fallback model and the words reach TextEdit and the history.

#### Scenario Contract
Prompt: `I want my dictation to still come through when the online service cannot be reached.`

Needs: recording, network-backend, api-key, model-download, permission

Desired user-visible outcome: The spoken words appear in TextEdit while Wi-Fi is off and the history gains the row.

#### Test Execution
> **Feature File:** [MUE-017](dictation/hosted-dictation-fallback.md)
> **Catalog:** [dictation/hosted-dictation-fallback.md](../feature-catalog/dictation/hosted-dictation-fallback.md)

### MUE-018 | Voice notes

#### Description
The button records a note, reads **Stop Voice Note** while it runs and leaves one transcript row under **TODAY**.

#### Scenario Contract
Prompt: `I want to say a quick note out loud and have muesli keep the words for me.`

Needs: recording, model-download, permission

Desired user-visible outcome: The note's transcript shows under **TODAY** and the command reports a saved row with words.

#### Test Execution
> **Feature File:** [MUE-018](dictation/voice-notes.md)
> **Catalog:** [dictation/voice-notes.md](../feature-catalog/dictation/voice-notes.md)

### MUE-019 | Microphone selection

#### Description
A chosen input device shows on the **Microphone** row, survives a restart and records a dictation.

#### Scenario Contract
Prompt: `I want dictation to listen through a particular microphone on this Mac.`

Needs: recording, model-download, permission

Desired user-visible outcome: The chosen device stays on the row after a restart and a dictation made with it reaches TextEdit and the history.

#### Test Execution
> **Feature File:** [MUE-019](dictation/microphone-selection.md)
> **Catalog:** [dictation/microphone-selection.md](../feature-catalog/dictation/microphone-selection.md)

---

## 8. TRANSCRIPTION MODELS (`MUE-020..MUE-036`, `MUE-266..MUE-267`)

### MUE-020 | Models page

#### Description
The category control switches the model list and a delete action asks for confirmation before it removes a downloaded model.

#### Scenario Contract
Prompt: `I want to see the models muesli offers, switch between the categories and check what each card lets me do.`

Needs: model-download

Desired user-visible outcome: The category buttons switch the content, the **Parakeet Family** menu lists its four variants and cancelling the **Whisper** delete confirmation leaves the card unchanged.

#### Test Execution
> **Feature File:** [MUE-020](transcription-models/models-page.md)
> **Catalog:** [transcription-models/models-page.md](../feature-catalog/transcription-models/models-page.md)

### MUE-021 | Model downloads

#### Description
A model download reports its progress, stops on the pause button, continues from the same place and ends with the downloaded badge.

#### Scenario Contract
Prompt: `I want to download a Whisper model and watch the progress, pause it once and let it finish.`

Needs: model-download

Desired user-visible outcome: The download shows live progress, stops on **Pause**, continues when **Download** is pressed again and ends with the **Downloaded** badge.

#### Test Execution
> **Feature File:** [MUE-021](transcription-models/model-downloads.md)
> **Catalog:** [transcription-models/model-downloads.md](../feature-catalog/transcription-models/model-downloads.md)

### MUE-022 | MedASR license terms

#### Description
The terms alert shows the agreement, records nothing on **Cancel**, starts the download after **Agree & Continue** and leaves the card offering a selection action.

#### Scenario Contract
Prompt: `I want to download MedASR and see the terms muesli asks me to accept before it starts.`

Needs: model-download

Desired user-visible outcome: The alert comes before the download, **Cancel** leaves the card on **Download** and **Agree & Continue** starts a transfer that ends as **Downloaded** with no second prompt.

#### Test Execution
> **Feature File:** [MUE-022](transcription-models/med-asr-terms.md)
> **Catalog:** [transcription-models/med-asr-terms.md](../feature-catalog/transcription-models/med-asr-terms.md)

### MUE-023 | Parakeet speech backend

#### Description
The Parakeet v3 variant installs from the **Parakeet Family** card, becomes the active model with **English** as its language and transcribes the fixture audio file.

#### Scenario Contract
Prompt: `I want to install a Parakeet variant, make it my dictation model and check that it transcribes my audio file.`

Needs: recording, model-download

Desired user-visible outcome: The card installs **Parakeet v3**, shows it as **Active** with **English** and the command returns a transcript through `parakeet-v3`.

#### Test Execution
> **Feature File:** [MUE-023](transcription-models/parakeet-backend.md)
> **Catalog:** [transcription-models/parakeet-backend.md](../feature-catalog/transcription-models/parakeet-backend.md)

### MUE-024 | Whisper speech backend

#### Description
A meeting recorded with **Whisper Small Multilingual** as its final model returns a transcript that writes `Velmoor` as one word.

#### Scenario Contract
Prompt: `I want to record a short meeting with Whisper and see that it writes our product name the way my dictionary spells it.`

Needs: recording, permission, model-download

Desired user-visible outcome: The meeting transcript comes from **Whisper Small Multilingual** and writes the invented product name as the one word `Velmoor`.

#### Test Execution
> **Feature File:** [MUE-024](transcription-models/whisper-backend.md)
> **Catalog:** [transcription-models/whisper-backend.md](../feature-catalog/transcription-models/whisper-backend.md)

### MUE-025 | Qwen3 ASR backend

#### Description
The **Qwen3 ASR** card installs the model, sets it active with **Auto-detect** and the installed model returns a transcript of the fixture audio file.

#### Scenario Contract
Prompt: `I want to try the experimental Qwen model, make it my dictation model and check that it transcribes my audio file.`

Needs: recording, model-download

Desired user-visible outcome: The card installs the model, shows it as **Active** with **Auto-detect** and the command returns a transcript through `qwen3-asr`.

#### Test Execution
> **Feature File:** [MUE-025](transcription-models/qwen3-backend.md)
> **Catalog:** [transcription-models/qwen3-backend.md](../feature-catalog/transcription-models/qwen3-backend.md)

### MUE-266 | Granite Speech backend

#### Description
The **Granite Speech 4.1** card installs the model, the **Final transcript** menu takes it and a re-transcription of the fixture recording returns a transcript.

#### Scenario Contract
Prompt: `I want to try the experimental Granite model on a finished meeting and check the transcript it writes.`

Needs: recording, model-download

Desired user-visible outcome: The card installs the model, the **Final transcript** row reads **Granite Speech 4.1** and the re-transcription ends with **Re-transcription complete**.

#### Test Execution
> **Feature File:** [MUE-266](transcription-models/granite-speech-backend.md)
> **Catalog:** [transcription-models/granite-speech-backend.md](../feature-catalog/transcription-models/granite-speech-backend.md)

### MUE-267 | Voxtral backend

#### Description
The **Voxtral Mini** card installs the model, the **Final transcript** menu takes it and a re-transcription of the fixture recording returns a transcript.

#### Scenario Contract
Prompt: `I want to try the experimental Voxtral model on a finished meeting and check the transcript it writes.`

Needs: recording, model-download

Desired user-visible outcome: The card installs the model, the **Final transcript** row reads **Voxtral Mini** and the re-transcription ends with **Re-transcription complete**.

#### Test Execution
> **Feature File:** [MUE-267](transcription-models/voxtral-backend.md)
> **Catalog:** [transcription-models/voxtral-backend.md](../feature-catalog/transcription-models/voxtral-backend.md)

### MUE-026 | Bodhan speech backend

#### Description
The **Precision**, **Output** and language controls on the **Bodhan Flex** card reach Settings and a dictation then returns text.

#### Scenario Contract
Prompt: `I want to choose the Bodhan Flex precision and output script, then dictate the fixture script with that model.`

Needs: model-download, recording, permission

Desired user-visible outcome: The size label follows the **Precision** choice, **Bodhan output** reads **Romanized** in Settings and the new dictation row holds text.

#### Test Execution
> **Feature File:** [MUE-026](transcription-models/bodhan-backend.md)
> **Catalog:** [transcription-models/bodhan-backend.md](../feature-catalog/transcription-models/bodhan-backend.md)

### MUE-027 | Nemotron streaming backend

#### Description
**Set Active** makes Nemotron the live caption model in **English**, Settings reports one model for live and final text and the command returns a transcript.

#### Scenario Contract
Prompt: `I want the live meeting text to use Nemotron in English and I want to see what it writes for a recorded file.`

Needs: model-download, recording

Desired user-visible outcome: The card becomes the active live model, Settings reports one model for the live and final text in **English** and the command returns a non-empty transcript.

#### Test Execution
> **Feature File:** [MUE-027](transcription-models/nemotron-backend.md)
> **Catalog:** [transcription-models/nemotron-backend.md](../feature-catalog/transcription-models/nemotron-backend.md)

### MUE-028 | Cohere Transcribe backend

#### Description
The **Cohere language** choice follows the card, no live preview row appears for Cohere and a dictation returns text after the stop.

#### Scenario Contract
Prompt: `I want to dictate with Cohere in English and see the words only after I stop speaking.`

Needs: model-download, recording, permission

Desired user-visible outcome: **Cohere language** follows the card menu, no preview row shows for Cohere and the new row gains text after the stop.

#### Test Execution
> **Feature File:** [MUE-028](transcription-models/cohere-backend.md)
> **Catalog:** [transcription-models/cohere-backend.md](../feature-catalog/transcription-models/cohere-backend.md)

### MUE-029 | SenseVoice backend

#### Description
**SenseVoice Small** opens from **Experimental**, offers no language choice and returns text for the fixture script.

#### Scenario Contract
Prompt: `I want to try the small SenseVoice model for a dictation and see what it asks me to choose first.`

Needs: model-download, recording, permission

Desired user-visible outcome: The card is found inside **Experimental**, carries no language control and a dictation returns text.

#### Test Execution
> **Feature File:** [MUE-029](transcription-models/sense-voice-backend.md)
> **Catalog:** [transcription-models/sense-voice-backend.md](../feature-catalog/transcription-models/sense-voice-backend.md)

### MUE-030 | MedASR backend

#### Description
**Cancel** leaves MedASR undownloaded, **Agree & Continue** saves the acceptance and a dictation then returns text.

#### Scenario Contract
Prompt: `I want to read the MedASR terms, cancel once and then accept them so I can dictate with that model.`

Needs: model-download, recording, permission

Desired user-visible outcome: The alert appears before any download, only **Agree & Continue** leads to an **Active** model and that model then returns text.

#### Test Execution
> **Feature File:** [MUE-030](transcription-models/med-asr-backend.md)
> **Catalog:** [transcription-models/med-asr-backend.md](../feature-catalog/transcription-models/med-asr-backend.md)

### MUE-031 | Apple Speech backend

#### Description
**Apple Speech** becomes the dictation model and the live caption model, shows a locale choice and a system managed size and returns text for the fixture script.

#### Scenario Contract
Prompt: `I want to dictate with the speech model that comes with the Mac and check which language it uses.`

Needs: recording, permission

Desired user-visible outcome: The card offers a locale menu with **System managed** and no **Delete**, both the dictation and the live transcript use it and the dictation returns text.

#### Test Execution
> **Feature File:** [MUE-031](transcription-models/apple-speech-backend.md)
> **Catalog:** [transcription-models/apple-speech-backend.md](../feature-catalog/transcription-models/apple-speech-backend.md)

### MUE-032 | Gemma audio backend

#### Description
A downloaded Gemma 4 model becomes the dictation model and one spoken line of the fixture script is saved as text on **Dictations**.

#### Scenario Contract
Prompt: `I want to dictate with a Gemma 4 model that runs on my Mac and keep the result in my dictations.`

Needs: recording, model-download, permission

Desired user-visible outcome: The card shows **Active**, the **Dictation model** row names `Gemma 4 E2B` and a dictation made with it adds a row with text on **Dictations**.

#### Test Execution
> **Feature File:** [MUE-032](transcription-models/gemma-audio-backend.md)
> **Catalog:** [transcription-models/gemma-audio-backend.md](../feature-catalog/transcription-models/gemma-audio-backend.md)

### MUE-033 | OpenAI dictation backend

#### Description
With OpenAI as the provider and a key saved, the connection test succeeds and one spoken line of the fixture script is saved as a dictation.

#### Scenario Contract
Prompt: `I want to dictate with my OpenAI key and see the transcript come back from OpenAI.`

Needs: recording, network-backend, api-key, model-download, permission

Desired user-visible outcome: The **Model** and **Connection** rows appear after the key is saved, **Test connection** ends with **Connected** and the newest row on **Dictations** holds a transcript of the line you read.

#### Test Execution
> **Feature File:** [MUE-033](transcription-models/openai-dictation-backend.md)
> **Catalog:** [transcription-models/openai-dictation-backend.md](../feature-catalog/transcription-models/openai-dictation-backend.md)

### MUE-034 | OpenRouter dictation backend

#### Description
With OpenRouter as the provider, the account and model rows show, one spoken line of the fixture script is saved as a dictation and a typed custom model id survives leaving the pane.

#### Scenario Contract
Prompt: `I want to dictate through OpenRouter and pin the transcription model I prefer.`

Needs: recording, network-backend, api-key, model-download, permission

Desired user-visible outcome: The **Model** and **Custom model ID** rows appear, the newest row on **Dictations** holds a transcript of the line you read and the typed custom model id is still in the field after you leave the pane.

#### Test Execution
> **Feature File:** [MUE-034](transcription-models/openrouter-dictation-backend.md)
> **Catalog:** [transcription-models/openrouter-dictation-backend.md](../feature-catalog/transcription-models/openrouter-dictation-backend.md)

### MUE-035 | Whisper language

#### Description
The **Whisper language** row shows only for a multilingual Whisper model, offers **Cantonese**, keeps the choice and disappears for an English-only model.

#### Scenario Contract
Prompt: `I want to pin the language my Whisper model decodes and see the row follow the model I pick.`

Needs: model-download

Desired user-visible outcome: The **Whisper language** row appears for **Whisper Large Turbo Multilingual**, offers **Cantonese**, shows **Cantonese** after the choice and is gone once **Whisper Tiny English** is the dictation model.

#### Test Execution
> **Feature File:** [MUE-035](transcription-models/whisper-language.md)
> **Catalog:** [transcription-models/whisper-language.md](../feature-catalog/transcription-models/whisper-language.md)

### MUE-036 | Bodhan language

#### Description
The **Bodhan language** row offers only the languages of the active Bodhan model and keeps **Tamil** across a model change.

#### Scenario Contract
Prompt: `I want the language menu to match the Bodhan model I picked and to keep my choice when I switch models.`

Needs: model-download

Desired user-visible outcome: The **Bodhan language** row lists no **Chhattisgarhi** or **Haryanvi** for **Bodhan Core**, keeps **Tamil** when **Bodhan Flex** becomes the dictation model and offers **Chhattisgarhi** and **Haryanvi** there.

#### Test Execution
> **Feature File:** [MUE-036](transcription-models/bodhan-language.md)
> **Catalog:** [transcription-models/bodhan-language.md](../feature-catalog/transcription-models/bodhan-language.md)

---

## 9. MEETING RECORDING (`MUE-037..MUE-058`, `MUE-230..MUE-232`)

### MUE-037 | Start and stop a meeting recording

#### Description
The menu bar starts the meeting, the header shows the running controls, **Stop** saves the meeting and its **Transcript** holds the spoken words.

#### Scenario Contract
Prompt: `I want to start a meeting recording from the menu bar and stop it when the meeting is over.`

Needs: recording, model-download, permission

Desired user-visible outcome: The meeting starts from the menu bar, records while you read and stops into a meeting whose **Transcript** holds the words you spoke.

#### Test Execution
> **Feature File:** [MUE-037](meeting-recording/start-stop-meeting.md)
> **Catalog:** [meeting-recording/start-stop-meeting.md](../feature-catalog/meeting-recording/start-stop-meeting.md)

### MUE-038 | Meeting microphone capture

#### Description
The meeting records from the system input, a change of the system input keeps recording and the transcript holds words from both inputs.

#### Scenario Contract
Prompt: `I want to record a meeting and switch from the Mac microphone to my headset while it records.`

Needs: recording, model-download, permission

Desired user-visible outcome: The meeting records through the input change and the transcript holds the words from both the built-in microphone and the headset.

#### Test Execution
> **Feature File:** [MUE-038](meeting-recording/meeting-microphone.md)
> **Catalog:** [meeting-recording/meeting-microphone.md](../feature-catalog/meeting-recording/meeting-microphone.md)

### MUE-039 | System audio capture

#### Description
A meeting that records a played file and a live voice saves a transcript with words from both sources.

#### Scenario Contract
Prompt: `I want a meeting to capture the sound another app plays as well as my own microphone.`

Needs: recording, model-download, permission

Desired user-visible outcome: The transcript holds a line with `four hundred and twenty tokens`, which only the headphones played.

#### Test Execution
> **Feature File:** [MUE-039](meeting-recording/system-audio-capture.md)
> **Catalog:** [meeting-recording/system-audio-capture.md](../feature-catalog/meeting-recording/system-audio-capture.md)

### MUE-040 | Core Audio tap capture

#### Description
The General pane reports System Audio access and a meeting that starts in silence captures a file another app plays.

#### Scenario Contract
Prompt: `I want to check that muesli has system audio access and that my meeting records what another app plays.`

Needs: recording, model-download, permission

Desired user-visible outcome: The **System Audio** row reports **Granted** and the transcript holds a line from the sound that only another app played.

#### Test Execution
> **Feature File:** [MUE-040](meeting-recording/core-audio-tap.md)
> **Catalog:** [meeting-recording/core-audio-tap.md](../feature-catalog/meeting-recording/core-audio-tap.md)

### MUE-041 | Live transcript

#### Description
The **Live** tab shows captions while speech arrives, its copy control confirms and the dictionary spelling appears in the live captions and the saved transcript.

#### Scenario Contract
Prompt: `I want to watch the live captions during a meeting and see my dictionary spelling in them.`

Needs: recording, model-download, permission

Desired user-visible outcome: The **Live** tab fills with captions while you speak, **Copy** confirms and every product mention in a solid bubble and in the saved transcript reads `Velmoor`.

#### Test Execution
> **Feature File:** [MUE-041](meeting-recording/live-transcript.md)
> **Catalog:** [meeting-recording/live-transcript.md](../feature-catalog/meeting-recording/live-transcript.md)

### MUE-042 | Transcript beside the indicator

#### Description
Resting the pointer on the pill shows a panel with the live captions and its header controls hide the panel without ending the meeting.

#### Scenario Contract
Prompt: `I want to hover the recording pill during a meeting and read the transcript right there.`

Needs: recording, model-download, permission

Desired user-visible outcome: Resting the pointer on the pill shows the **Live transcript** panel with your captions, and its chevron hides the panel without stopping the meeting.

#### Test Execution
> **Feature File:** [MUE-042](meeting-recording/floating-transcript.md)
> **Catalog:** [meeting-recording/floating-transcript.md](../feature-catalog/meeting-recording/floating-transcript.md)

### MUE-043 | Pause and resume a recording

#### Description
The action panel entry swaps between **Pause recording** and **Resume recording**, the menu bar offers the resume item while paused and one saved transcript holds the words from before and after the pause.

#### Scenario Contract
Prompt: `I want to pause a meeting recording for a moment and then carry on in the same meeting.`

Needs: recording, model-download, permission

Desired user-visible outcome: The panel entry swaps between **Pause recording** and **Resume recording**, the menu bar offers **Resume Meeting Recording** while paused and one saved transcript holds the words from before and after the pause.

#### Test Execution
> **Feature File:** [MUE-043](meeting-recording/pause-resume-recording.md)
> **Catalog:** [meeting-recording/pause-resume-recording.md](../feature-catalog/meeting-recording/pause-resume-recording.md)

### MUE-044 | Screen recording of a meeting

#### Description
The meeting records the chosen display into a clip, the clip stays with the meeting and it plays back what the screen showed.

#### Scenario Contract
Prompt: `I want to record my screen during a meeting and watch the clip again afterwards.`

Needs: recording, model-download, permission

Desired user-visible outcome: The clip records after you confirm a source, it stays with the meeting and it plays back what the screen showed.

#### Test Execution
> **Feature File:** [MUE-044](meeting-recording/screen-recording.md)
> **Catalog:** [meeting-recording/screen-recording.md](../feature-catalog/meeting-recording/screen-recording.md)

### MUE-045 | Choose the screen to record

#### Description
A screen recording of a chosen window starts only after the source is picked in the confirmation sheet.

#### Scenario Contract
Prompt: `I want to record a window in my meeting and see that nothing is captured until I confirm the window.`

Needs: recording, model-download, permission

Desired user-visible outcome: The sheet lists a window, **Record Screen** becomes enabled only after a card is picked and the meeting shows **Recording screen** and a saved clip after **Stop**.

#### Test Execution
> **Feature File:** [MUE-045](meeting-recording/screen-source-picker.md)
> **Catalog:** [meeting-recording/screen-source-picker.md](../feature-catalog/meeting-recording/screen-source-picker.md)

### MUE-046 | Echo cancellation

#### Description
Speaker playback that the microphone hears does not appear a second time on the microphone lines of the transcript.

#### Scenario Contract
Prompt: `I want to play the other speaker through my Mac speakers and still get a transcript where their words are not repeated as mine.`

Needs: recording, model-download, permission

Desired user-visible outcome: The lines labelled **You** contain only the words you read from part A, and no part B sentence appears on a **You** line.

#### Test Execution
> **Feature File:** [MUE-046](meeting-recording/echo-cancellation.md)
> **Catalog:** [meeting-recording/echo-cancellation.md](../feature-catalog/meeting-recording/echo-cancellation.md)

### MUE-047 | Speaker labels

#### Description
The transcript of a meeting with one microphone voice and one played-back voice labels every line with its speaker.

#### Scenario Contract
Prompt: `I want each line of my meeting transcript to tell me who spoke it.`

Needs: recording, model-download, permission

Desired user-visible outcome: Every line carries a time and a speaker label, the lines you read show **You** and the played-back lines show a label other than **You**.

#### Test Execution
> **Feature File:** [MUE-047](meeting-recording/speaker-labels.md)
> **Catalog:** [meeting-recording/speaker-labels.md](../feature-catalog/meeting-recording/speaker-labels.md)

### MUE-048 | Identify in-room speakers

#### Description
A meeting with two in-room voices splits the microphone lines into **Local speaker 1** and **Local speaker 2**.

#### Scenario Contract
Prompt: `I want my in-person meeting to show which of the two people in the room said each line.`

Needs: recording, model-download, permission

Desired user-visible outcome: At least one microphone line is labelled **Local speaker 1** and at least one is labelled **Local speaker 2**.

#### Test Execution
> **Feature File:** [MUE-048](meeting-recording/diarize-microphone.md)
> **Catalog:** [meeting-recording/diarize-microphone.md](../feature-catalog/meeting-recording/diarize-microphone.md)

### MUE-049 | Speaker labeling failure signal

#### Description
A meeting whose system speaker labeling finds no speaker still finishes with a transcript in which every remote line carries a label.

#### Scenario Contract
Prompt: `I want to know what the transcript shows when speaker labeling of the other side does not find a speaker.`

Needs: recording, model-download, permission

Desired user-visible outcome: The meeting reaches **Completed**, the transcript shows the part B lines and each of those lines reads **Others**, which is the fallback after a failed speaker labelling. Record `SKIP` when the lines carry numbered speaker labels, since no failure happened.

#### Test Execution
> **Feature File:** [MUE-049](meeting-recording/system-diarization-failure.md)
> **Catalog:** [meeting-recording/system-diarization-failure.md](../feature-catalog/meeting-recording/system-diarization-failure.md)

### MUE-050 | Save the meeting recording

#### Description
With the asking value set, the end of a meeting shows **Keep meeting audio?** and **Keep Audio** leaves a playable recording on the meeting.

#### Scenario Contract
Prompt: `I want muesli to ask me at the end of a meeting whether it should keep the audio.`

Needs: recording, model-download, permission

Desired user-visible outcome: The alert appears at the stop, **Keep Audio** closes it and the completed meeting shows an audio player and **Show recording in Finder**.

#### Test Execution
> **Feature File:** [MUE-050](meeting-recording/recording-save-policy.md)
> **Catalog:** [meeting-recording/recording-save-policy.md](../feature-catalog/meeting-recording/recording-save-policy.md)

### MUE-051 | Import an audio file

#### Description
An imported audio file becomes a meeting whose transcript uses the dictionary spelling of the fixture product.

#### Scenario Contract
Prompt: `I want to import an audio recording and have my dictionary spelling applied to its transcript.`

Needs: model-download

Desired user-visible outcome: The transcript of the imported meeting spells the product `Velmoor` and never shows `vel more`.

#### Test Execution
> **Feature File:** [MUE-051](meeting-recording/audio-file-import.md)
> **Catalog:** [meeting-recording/audio-file-import.md](../feature-catalog/meeting-recording/audio-file-import.md)

### MUE-052 | Chunk cut waits for the speech end

#### Description
A reading that lasts longer than five seconds without a pause stays in one **You** line that ends when the reading ends.

#### Scenario Contract
Prompt: `I want my live transcript to break at my pauses, not in the middle of a sentence.`

Needs: recording, model-download, permission

Desired user-visible outcome: The **You** line appears only after you stop speaking and holds the whole phrase you read.

#### Test Execution
> **Feature File:** [MUE-052](meeting-recording/forced-chunk-rotation.md)
> **Catalog:** [meeting-recording/forced-chunk-rotation.md](../feature-catalog/meeting-recording/forced-chunk-rotation.md)

### MUE-053 | Quick note meeting

#### Description
A click on the round button starts a recording at once, shows live lines as you speak and leaves one finished meeting row behind.

#### Scenario Contract
Prompt: `I want to start a meeting right now without an invite and see the new meeting in my list.`

Needs: recording, model-download, permission

Desired user-visible outcome: A new meeting titled `Meeting` records at once from the round button, its live lines follow your voice and the same meeting is finished after **Stop**.

#### Test Execution
> **Feature File:** [MUE-053](meeting-recording/quick-note.md)
> **Catalog:** [meeting-recording/quick-note.md](../feature-catalog/meeting-recording/quick-note.md)

### MUE-054 | Follow-up meeting

#### Description
A follow-up started from a finished meeting becomes a new meeting named after the earlier one and leaves the earlier meeting and its transcript in place.

#### Scenario Contract
Prompt: `I want to start the next meeting from the one I finished, so the two stay connected.`

Needs: recording, model-download, permission

Desired user-visible outcome: A new meeting named after the earlier one records at once, is marked **Follow-up meeting** in the list and the earlier meeting keeps its transcript.

#### Test Execution
> **Feature File:** [MUE-054](meeting-recording/follow-up-meeting.md)
> **Catalog:** [meeting-recording/follow-up-meeting.md](../feature-catalog/meeting-recording/follow-up-meeting.md)

### MUE-055 | Resume a finished meeting

#### Description
Resume adds a new spoken part to the earlier transcript of the same meeting and leaves one meeting row with a longer duration.

#### Scenario Contract
Prompt: `I want to add a second part to a meeting I already finished, without losing the first part.`

Needs: recording, model-download, permission

Desired user-visible outcome: The earlier transcript is still shown, the new words follow it on the same meeting and the duration is larger than before.

#### Test Execution
> **Feature File:** [MUE-055](meeting-recording/resume-meeting.md)
> **Catalog:** [meeting-recording/resume-meeting.md](../feature-catalog/meeting-recording/resume-meeting.md)

### MUE-056 | Discard a recording

#### Description
Discarding a live recording with the notes box left clear keeps the typed note and turns the meeting into a Note only row.

#### Scenario Contract
Prompt: `I want to stop a meeting I just started and throw the audio away but keep the note I typed.`

Needs: recording, model-download, permission

Desired user-visible outcome: The alert offers the notes choice, the main button title follows the box and the meeting stays as **Note only** with the typed note.

#### Test Execution
> **Feature File:** [MUE-056](meeting-recording/discard-recording.md)
> **Catalog:** [meeting-recording/discard-recording.md](../feature-catalog/meeting-recording/discard-recording.md)

### MUE-057 | Recording file format

#### Description
With the default format WAV, the next saved meeting recording is a two-channel .wav file that Finder shows selected after **Show recording in Finder**.

#### Scenario Contract
Prompt: `I want to choose the file type of my meeting recordings and then confirm the saved file matches.`

Needs: recording, model-download, permission

Desired user-visible outcome: The **Recording format** row follows the save setting and a fresh setting saves a file whose name ends in `.wav` with two channels.

#### Test Execution
> **Feature File:** [MUE-057](meeting-recording/recording-format.md)
> **Catalog:** [meeting-recording/recording-format.md](../feature-catalog/meeting-recording/recording-format.md)

### MUE-058 | Microphone recovery

#### Description
Silencing the microphone while the Mac plays audio raises the silent microphone banner and speaking again clears it.

#### Scenario Contract
Prompt: `I want to see the warning when my microphone stops picking up my voice during a meeting.`

Needs: recording, model-download, permission

Desired user-visible outcome: The silent microphone banner appears while your voice is gone and clears after speech returns.

#### Test Execution
> **Feature File:** [MUE-058](meeting-recording/microphone-recovery.md)
> **Catalog:** [meeting-recording/microphone-recovery.md](../feature-catalog/meeting-recording/microphone-recovery.md)

### MUE-230 | Voice memory

#### Description
The first imported meeting keeps one voice sample for each named speaker and a second import of the same file with the switch off adds no sample.

#### Scenario Contract
Prompt: `I want muesli to remember the voices of my meetings so it can recognize the people who spoke later.`

Needs: recording, model-download

Desired user-visible outcome: The first import keeps one voice sample for each named speaker and the second import with the switch off adds no sample and no unnamed voice.

#### Test Execution
> **Feature File:** [MUE-230](meeting-recording/voice-memory.md)
> **Catalog:** [meeting-recording/voice-memory.md](../feature-catalog/meeting-recording/voice-memory.md)

### MUE-231 | Automatic speaker naming

#### Description
The second import of the same audio file carries `Captain Teasel` on the label of the voice that the first import taught.

#### Scenario Contract
Prompt: `I want muesli to put a person's name on the speaker label when it hears that voice again.`

Needs: model-download

Desired user-visible outcome: The second import puts `Captain Teasel` on the label of the taught voice, that label carries the waveform mark and the label of the other voice stays generic.

#### Test Execution
> **Feature File:** [MUE-231](meeting-recording/automatic-speaker-naming.md)
> **Catalog:** [meeting-recording/automatic-speaker-naming.md](../feature-catalog/meeting-recording/automatic-speaker-naming.md)

### MUE-232 | Live speaker names

#### Description
A remote caption in the **Live** tab shows `Doctor Bramble (provisional)` while the meeting records, and the saved transcript carries no provisional marking.

#### Scenario Contract
Prompt: `I want to see the name of a person I know on the live captions while my meeting records.`

Needs: recording, model-download, permission

Desired user-visible outcome: A remote caption in the **Live** tab shows `Doctor Bramble (provisional)` while the meeting records, every line you read stays **You**, and the saved transcript carries no `(provisional)` marking.

#### Test Execution
> **Feature File:** [MUE-232](meeting-recording/live-speaker-names.md)
> **Catalog:** [meeting-recording/live-speaker-names.md](../feature-catalog/meeting-recording/live-speaker-names.md)

---

## 10. MEETING DETECTION (`MUE-059..MUE-078`)

### MUE-059 | Meeting detection

#### Description
A detected call on the listed platform starts a meeting recording and shows no detected meeting card.

#### Scenario Contract
Prompt: `I want a call on my usual platform to start recording by itself, with no card to click.`

Needs: recording, model-download, permission

Desired user-visible outcome: No **Meeting detected** card appears and the menu shows that a meeting recording has started.

#### Test Execution
> **Feature File:** [MUE-059](meeting-detection/meeting-detection-signals.md)
> **Catalog:** [meeting-detection/meeting-detection-signals.md](../feature-catalog/meeting-detection/meeting-detection-signals.md)

### MUE-060 | Browser call detection

#### Description
A meeting page in the front browser window is reported as a detected meeting, while an empty page in the same window is not.

#### Scenario Contract
Prompt: `I keep my calls in a browser tab and I want muesli to notice the call by itself.`

Needs: permission

Desired user-visible outcome: The empty page produces no card and the fixture meeting page produces the **Meeting detected** card naming **Google Meet**.

#### Test Execution
> **Feature File:** [MUE-060](meeting-detection/browser-meeting-activity.md)
> **Catalog:** [meeting-detection/browser-meeting-activity.md](../feature-catalog/meeting-detection/browser-meeting-activity.md)

### MUE-061 | Camera activity detection

#### Description
A running camera plus a near calendar event is reported as a detected meeting, while the same calendar event without the camera is not.

#### Scenario Contract
Prompt: `I want muesli to notice a video call from my camera and a near calendar event.`

Needs: calendar-event, permission

Desired user-visible outcome: No card appears while only the calendar event is near and a card appears once the camera runs.

#### Test Execution
> **Feature File:** [MUE-061](meeting-detection/camera-activity.md)
> **Catalog:** [meeting-detection/camera-activity.md](../feature-catalog/meeting-detection/camera-activity.md)

### MUE-062 | Microphone activity detection

#### Description
A microphone that runs alone stays quiet and the same microphone activity with a calendar event about to start produces the detected meeting card.

#### Scenario Contract
Prompt: `I talk in another app and I want muesli to tell me when that talk is a meeting.`

Needs: calendar-event, permission

Desired user-visible outcome: No card appears while only the microphone runs and a card appears once the fixture event is less than five minutes away.

#### Test Execution
> **Feature File:** [MUE-062](meeting-detection/microphone-activity.md)
> **Catalog:** [meeting-detection/microphone-activity.md](../feature-catalog/meeting-detection/microphone-activity.md)

### MUE-063 | App audio attribution

#### Description
The detected meeting card carries the name of the desktop app that holds the microphone.

#### Scenario Contract
Prompt: `I want muesli to name the app I am calling from, not just say that a call is going on.`

Needs: permission

Desired user-visible outcome: The card names the app that holds the microphone.

#### Test Execution
> **Feature File:** [MUE-063](meeting-detection/audio-attribution.md)
> **Catalog:** [meeting-detection/audio-attribution.md](../feature-catalog/meeting-detection/audio-attribution.md)

### MUE-064 | Detected meeting prompt

#### Description
The detected meeting card names the platform, holds while the pointer rests on it and starts a meeting recording from its button.

#### Scenario Contract
Prompt: `I want to see what muesli offers when it notices a call by itself.`

Needs: recording, model-download, permission

Desired user-visible outcome: The card shows **Meeting detected** with **Google Meet** below it and a **Start Transcribing** button and the bar pauses under the pointer and the click starts a meeting recording.

#### Test Execution
> **Feature File:** [MUE-064](meeting-detection/detection-notification.md)
> **Catalog:** [meeting-detection/detection-notification.md](../feature-catalog/meeting-detection/detection-notification.md)

### MUE-065 | Detected meeting notifications

#### Description
The switch hides the muted app list and stops the card while it is off and restores both when it is switched on again.

#### Scenario Contract
Prompt: `I want to turn the detected meeting card off for a while and back on when I need it.`

Needs: permission

Desired user-visible outcome: The muted app list hides with the switch off and no card appears and the card returns with the switch on.

#### Test Execution
> **Feature File:** [MUE-065](meeting-detection/detection-notification-setting.md)
> **Catalog:** [meeting-detection/detection-notification-setting.md](../feature-catalog/meeting-detection/detection-notification-setting.md)

### MUE-066 | Mute detection for an app

#### Description
A meeting in a muted app raises no prompt and the same meeting raises the prompt after the app is unmuted.

#### Scenario Contract
Prompt: `I want muesli to stop asking me about calls in an app I have muted and to ask again when I unmute it.`

Needs: permission

Desired user-visible outcome: No prompt appears while Chrome is muted and a **Meeting detected** prompt appears within a minute of unmuting it.

#### Test Execution
> **Feature File:** [MUE-066](meeting-detection/mute-detection-apps.md)
> **Catalog:** [meeting-detection/mute-detection-apps.md](../feature-catalog/meeting-detection/mute-detection-apps.md)

### MUE-067 | Auto-record detected meetings

#### Description
A detected Google Meet call starts a recording with no prompt and the new meeting shows in the library as recording.

#### Scenario Contract
Prompt: `I want a call on a platform I trust to start recording by itself without asking me first.`

Needs: recording, permission

Desired user-visible outcome: No prompt appears, the banner above the meeting list reads **Recording now** and the command lists a meeting titled `Google Meet`.

#### Test Execution
> **Feature File:** [MUE-067](meeting-detection/auto-record-detected.md)
> **Catalog:** [meeting-detection/auto-record-detected.md](../feature-catalog/meeting-detection/auto-record-detected.md)

### MUE-068 | Stop recording when a meeting ends

#### Description
With the switch on, losing the meeting tab raises the **Meeting signal lost** prompt and **Stop Transcribing** ends the recording.

#### Scenario Contract
Prompt: `I want muesli to notice when my call ends and offer to stop the recording.`

Needs: recording, permission

Desired user-visible outcome: The switch stays on, the command lists the meeting as `recording`, the **Meeting signal lost** prompt appears within a minute of closing the tab and **Stop Transcribing** ends the recording.

#### Test Execution
> **Feature File:** [MUE-068](meeting-detection/auto-stop-meeting.md)
> **Catalog:** [meeting-detection/auto-stop-meeting.md](../feature-catalog/meeting-detection/auto-stop-meeting.md)

### MUE-069 | Calendar monitoring

#### Description
An event created, renamed and deleted in Apple Calendar appears, changes and leaves the upcoming list while muesli stays open.

#### Scenario Contract
Prompt: `I want to see a meeting I just added to my calendar in muesli without restarting it.`

Needs: calendar-event, permission

Desired user-visible outcome: The new event shows in **Coming Up**, its new title replaces the old one and the row leaves after the delete, all without a restart.

#### Test Execution
> **Feature File:** [MUE-069](meeting-detection/calendar-monitor.md)
> **Catalog:** [meeting-detection/calendar-monitor.md](../feature-catalog/meeting-detection/calendar-monitor.md)

### MUE-070 | Calendar access

#### Description
The row shows **Granted** with access, turns to **Open Settings** without access, opens the right system pane and returns to **Granted** after access comes back.

#### Scenario Contract
Prompt: `I want to see whether muesli can read my calendar and get to the setting that controls it.`

Needs: permission

Desired user-visible outcome: The row reads **Granted**, turns to **Open Settings** with the denied description, its button opens the Calendars list and the row reads **Granted** again once access returns.

#### Test Execution
> **Feature File:** [MUE-070](meeting-detection/calendar-access.md)
> **Catalog:** [meeting-detection/calendar-access.md](../feature-catalog/meeting-detection/calendar-access.md)

### MUE-071 | Include or hide calendars

#### Description
Hiding the `Lantern Orchard` calendar drops the fixture event from the meeting list and including the calendar again brings the event back.

#### Scenario Contract
Prompt: `I want to keep one of my calendars out of the meeting list and put it back later.`

Needs: calendar-event, permission

Desired user-visible outcome: The fixture event leaves the meeting list once its calendar is hidden and returns once the calendar is included again.

#### Test Execution
> **Feature File:** [MUE-071](meeting-detection/calendar-include-hide.md)
> **Catalog:** [meeting-detection/calendar-include-hide.md](../feature-catalog/meeting-detection/calendar-include-hide.md)

### MUE-072 | Upcoming meetings window

#### Description
An event set for tomorrow is absent under **Today only**, appears under **Three days** and is absent again once the value returns.

#### Scenario Contract
Prompt: `I want to see how far ahead muesli lists my meetings and change that range.`

Needs: calendar-event, permission

Desired user-visible outcome: The event set for tomorrow is missing under **Today only**, shows under **Tomorrow** after choosing **Three days** and is missing again once the saved value returns.

#### Test Execution
> **Feature File:** [MUE-072](meeting-detection/upcoming-meetings-window.md)
> **Catalog:** [meeting-detection/upcoming-meetings-window.md](../feature-catalog/meeting-detection/upcoming-meetings-window.md)

### MUE-073 | Scheduled meeting reminders

#### Description
A panel titled **Upcoming meeting** appears before the fixture event starts once **Reminder timing** is set to `3 minutes before`.

#### Scenario Contract
Prompt: `I want muesli to remind me a few minutes before a calendar meeting starts.`

Needs: calendar-event, permission

Desired user-visible outcome: The panel titled **Upcoming meeting** appears one to three minutes before the event start and its green button reads **Join & Transcribe**.

#### Test Execution
> **Feature File:** [MUE-073](meeting-detection/scheduled-meeting-notifications.md)
> **Catalog:** [meeting-detection/scheduled-meeting-notifications.md](../feature-catalog/meeting-detection/scheduled-meeting-notifications.md)

### MUE-074 | Calendar auto-record

#### Description
Turning on **Auto-record calendar meetings** starts a meeting recording for the fixture event that began three minutes earlier, with no confirmation panel in the way.

#### Scenario Contract
Prompt: `I want muesli to start recording a calendar meeting by itself even when I open the app a few minutes late.`

Needs: calendar-event, model-download, permission, recording

Desired user-visible outcome: A recording starts within a minute for an event that began three minutes earlier and the calendar title reaches the meeting list.

#### Test Execution
> **Feature File:** [MUE-074](meeting-detection/calendar-auto-record.md)
> **Catalog:** [meeting-detection/calendar-auto-record.md](../feature-catalog/meeting-detection/calendar-auto-record.md)

### MUE-075 | Default join action

#### Description
After **Default action** is set to **Transcribe Only**, the **Coming Up** row arms **Transcribe Only** on its main button, keeps the other two actions in its chevron menu and starts a recording without opening a browser.

#### Scenario Contract
Prompt: `I join my calls in another app and I want the green button in muesli to record without opening a browser.`

Needs: calendar-event, model-download, permission, recording

Desired user-visible outcome: The row arms **Transcribe Only**, the chevron menu keeps the other two actions and that button starts a recording without opening a browser.

#### Test Execution
> **Feature File:** [MUE-075](meeting-detection/meeting-join-action.md)
> **Catalog:** [meeting-detection/meeting-join-action.md](../feature-catalog/meeting-detection/meeting-join-action.md)

### MUE-076 | Upcoming meetings in the menu bar

#### Description
The muesli menu lists the fixture event under a **Starts in** header with its submenu, and the menu bar title carries that meeting until the title switch is turned off.

#### Scenario Contract
Prompt: `I want to see my next meeting in the menu bar and open its details from the menu.`

Needs: calendar-event, permission

Desired user-visible outcome: The menu lists the fixture event under a **Starts in** header, its submenu holds both actions and the menu bar title carries the meeting until the switch is turned off.

#### Test Execution
> **Feature File:** [MUE-076](meeting-detection/upcoming-in-menu-bar.md)
> **Catalog:** [meeting-detection/upcoming-in-menu-bar.md](../feature-catalog/meeting-detection/upcoming-in-menu-bar.md)

### MUE-077 | Google Calendar account

#### Description
The **Calendars** section lists the calendars of this Mac by account with two links into macOS, and no Google sign-in control exists anywhere in the app.

#### Scenario Contract
Prompt: `I want to see my Google calendar meetings in muesli and I am looking for where to connect that account.`

Needs: calendar-event, permission

Desired user-visible outcome: The calendars of this Mac are listed by account, both links open their macOS app and no Google sign-in control appears anywhere in muesli.

#### Test Execution
> **Feature File:** [MUE-077](meeting-detection/google-calendar-account.md)
> **Catalog:** [meeting-detection/google-calendar-account.md](../feature-catalog/meeting-detection/google-calendar-account.md)

### MUE-078 | Meetings with a link only

#### Description
With the switch on, removing the join link from the fixture event takes it out of **Coming Up** and the menu bar list, and turning the switch off brings the row back.

#### Scenario Contract
Prompt: `I added a calendar event without a link and I want to know why muesli does not list it.`

Needs: calendar-event, permission

Desired user-visible outcome: The event leaves **Coming Up** and the menu bar list while the switch is on and returns as soon as the switch is off.

#### Test Execution
> **Feature File:** [MUE-078](meeting-detection/meeting-links-only.md)
> **Catalog:** [meeting-detection/meeting-links-only.md](../feature-catalog/meeting-detection/meeting-links-only.md)

---

## 11. MEETINGS LIBRARY (`MUE-079..MUE-093`, `MUE-233..MUE-241`, `MUE-268..MUE-269`)

### MUE-079 | Meetings screen

#### Description
The fixture row opens its meeting page from the keyboard and Escape brings the list back, while the scope menu and the switch change what the page shows.

#### Scenario Contract
Prompt: `I want to open a meeting from my list and then come back to the list.`

Needs: recording

Desired user-visible outcome: Return opens the meeting page, Escape returns to the list and the scope menu and the switch change what the page shows.

#### Test Execution
> **Feature File:** [MUE-079](meetings-library/meetings-screen.md)
> **Catalog:** [meetings-library/meetings-screen.md](../feature-catalog/meetings-library/meetings-screen.md)

### MUE-080 | Meeting folders

#### Description
A new folder shows an empty page and a count of `0`. Moving the meeting into it raises the count to `1` and deleting the folder leaves the meeting in the library.

#### Scenario Contract
Prompt: `I want to put a meeting into a new folder and then remove the folder again.`

Needs: recording

Desired user-visible outcome: The folder count goes from `0` to `1` as the meeting moves in and deleting the folder leaves the meeting listed without a folder badge.

#### Test Execution
> **Feature File:** [MUE-080](meetings-library/meeting-folders.md)
> **Catalog:** [meetings-library/meeting-folders.md](../feature-catalog/meetings-library/meeting-folders.md)

### MUE-081 | Meeting list filters

#### Description
**Oldest first** reverses the row order and **Last 2 days** then shows on the filter button while the rows older than two days leave the list.

#### Scenario Contract
Prompt: `I want to sort my meeting list the other way round and then narrow it to a shorter time range.`

Needs: recording

Desired user-visible outcome: **Oldest first** reverses the order and **Last 2 days** shows on the filter button while the rows older than two days leave the list. **All time** then clears the name and brings every row back.

#### Test Execution
> **Feature File:** [MUE-081](meetings-library/meeting-filters.md)
> **Catalog:** [meetings-library/meeting-filters.md](../feature-catalog/meetings-library/meeting-filters.md)

### MUE-082 | Meeting detail view

#### Description
The header shows the crumb, the title and a gray line with the start time and the length. Return copies the shown document, Option-Command-1 and Option-Command-2 swap it, Command-K lists every action and Escape goes back.

#### Scenario Contract
Prompt: `I want to read one meeting and drive its page from the keyboard.`

Needs: recording

Desired user-visible outcome: The header is the crumb, the title, the gray line and the switch alone, Return copies the shown document with a toast, the key caps swap the document, the panel lists the former header actions with their keys and Escape goes back.

#### Test Execution
> **Feature File:** [MUE-082](meetings-library/meeting-detail.md)
> **Catalog:** [meetings-library/meeting-detail.md](../feature-catalog/meetings-library/meeting-detail.md)

### MUE-083 | Meeting notes editing

#### Description
A checkbox line typed into the notes shows as a checkbox row and stays there after the meeting is reopened while the command reports `structured_notes`.

#### Scenario Contract
Prompt: `I want to add a checkbox line to a meeting's notes and find it there later.`

Needs: recording

Desired user-visible outcome: The typed line renders as a checkbox row and is still there after reopening while the command reports the meeting as `structured_notes`.

#### Test Execution
> **Feature File:** [MUE-083](meetings-library/meeting-notes.md)
> **Catalog:** [meetings-library/meeting-notes.md](../feature-catalog/meetings-library/meeting-notes.md)

### MUE-084 | Rich text notes editor

#### Description
The commands give the first line a large bold heading, one word bold, the third line a bullet marker and the last line a checkbox marker.

#### Scenario Contract
Prompt: `I want to take notes in a live meeting and shape them with the formatting buttons.`

Needs: recording, model-download, permission

Desired user-visible outcome: The commands give the first line a large bold heading, one word bold, the third line a `•` marker and the last line a `☐` marker.

#### Test Execution
> **Feature File:** [MUE-084](meetings-library/rich-text-editor.md)
> **Catalog:** [meetings-library/rich-text-editor.md](../feature-catalog/meetings-library/rich-text-editor.md)

### MUE-085 | Meeting transcript view

#### Description
The page opens on **Transcript** with one bubble per line. A line typed into the transcript editor is still the last bubble after reopening.

#### Scenario Contract
Prompt: `I want to read a meeting transcript and add a line to the end of it.`

Needs: recording

Desired user-visible outcome: The meeting opens on **Transcript** with a bubble per recorded line and the line added in the editor is still the last bubble after a reopen.

#### Test Execution
> **Feature File:** [MUE-085](meetings-library/transcript-view.md)
> **Catalog:** [meetings-library/transcript-view.md](../feature-catalog/meetings-library/transcript-view.md)

### MUE-086 | Meeting participants

#### Description
A typed name shows in the gray line under the title and in the people list. Removing it then restores the empty wording.

#### Scenario Contract
Prompt: `I want to add a colleague's name to a meeting and then take it off again.`

Needs: recording

Desired user-visible outcome: The typed name shows in the gray line under the title and in the popover list while its removal brings the empty wording back.

#### Test Execution
> **Feature File:** [MUE-086](meetings-library/meeting-participants.md)
> **Catalog:** [meetings-library/meeting-participants.md](../feature-catalog/meetings-library/meeting-participants.md)

### MUE-087 | Save a participant as a contact

#### Description
A new contact typed into the sheet is saved to Apple Contacts and then listed as a person of the meeting.

#### Scenario Contract
Prompt: `I want to add the person I met with as a new contact on this Mac.`

Needs: recording, permission

Desired user-visible outcome: The sheet saves without an alert and the meeting lists `Captain Teasel` as a person.

#### Test Execution
> **Feature File:** [MUE-087](meetings-library/meeting-contacts.md)
> **Catalog:** [meetings-library/meeting-contacts.md](../feature-catalog/meetings-library/meeting-contacts.md)

### MUE-088 | Recording player

#### Description
The saved audio plays from the media bar, pauses and seeks to another time by a drag on the waveform.

#### Scenario Contract
Prompt: `I want to play back the recording of my meeting and jump to a later part.`

Needs: recording

Desired user-visible outcome: The audio plays, the readout follows it and a drag on the waveform moves the readout to another time.

#### Test Execution
> **Feature File:** [MUE-088](meetings-library/recording-player.md)
> **Catalog:** [meetings-library/recording-player.md](../feature-catalog/meetings-library/recording-player.md)

### MUE-089 | Re-transcribe a recording

#### Description
A confirmed re-transcription ends with the new transcript saved, the two sides of a two-channel recording under their own speaker labels and the product name spelled `Velmoor`.

#### Scenario Contract
Prompt: `I want to run my saved recording through the model again so the transcript spells the product name right.`

Needs: recording, model-download

Desired user-visible outcome: The run ends with **Re-transcription complete**, the microphone lines read **You** or **Local speaker N**, the system lines read **Speaker N** and the new transcript spells the product `Velmoor`.

#### Test Execution
> **Feature File:** [MUE-089](meetings-library/re-transcription.md)
> **Catalog:** [meetings-library/re-transcription.md](../feature-catalog/meetings-library/re-transcription.md)

### MUE-265 | Automatic full pass after a meeting

#### Description
A meeting that ends with a saved recording is transcribed again in full without a click, the transcript is replaced, and the meeting cannot be edited while the pass runs.

#### Scenario Contract
Prompt: `I want each meeting transcribed again in full as soon as it ends, without asking for it.`

Needs: recording, model-download

Desired user-visible outcome: The meeting shows **Re-transcribing**, the transcript is replaced with no second completion banner, and the pencil button stays greyed until the pass ends.

#### Test Execution
> **Feature File:** [MUE-265](meetings-library/automatic-full-pass.md)
> **Catalog:** [meetings-library/automatic-full-pass.md](../feature-catalog/meetings-library/automatic-full-pass.md)

### MUE-090 | Rename a meeting

#### Description
A new title typed into the header is written to the meeting and survives closing and reopening it.

#### Scenario Contract
Prompt: `I want to give this meeting a clearer name so I can find it again.`

Needs: recording

Desired user-visible outcome: The new name shows in the header, in the meeting list and after the meeting is reopened.

#### Test Execution
> **Feature File:** [MUE-090](meetings-library/meeting-title-edit.md)
> **Catalog:** [meetings-library/meeting-title-edit.md](../feature-catalog/meetings-library/meeting-title-edit.md)

### MUE-091 | People directory

#### Description
A search narrows the people list and a meeting opens from the person who attended it.

#### Scenario Contract
Prompt: `I want to find the meetings I had with one of the people in my library.`

Needs: recording

Desired user-visible outcome: The search narrows the list to the matching person and a meeting opens from that person.

#### Test Execution
> **Feature File:** [MUE-091](meetings-library/people-directory.md)
> **Catalog:** [meetings-library/people-directory.md](../feature-catalog/meetings-library/people-directory.md)

### MUE-092 | Related meetings

#### Description
The shared people section lists the other meeting with the shared name and the chosen row opens that meeting.

#### Scenario Contract
Prompt: `I want to see the other meetings I had with the person in this one.`

Needs: recording, permission

Desired user-visible outcome: The section lists the other meeting with `Captain Teasel` and the chosen row opens that meeting.

#### Test Execution
> **Feature File:** [MUE-092](meetings-library/related-meetings.md)
> **Catalog:** [meetings-library/related-meetings.md](../feature-catalog/meetings-library/related-meetings.md)

### MUE-093 | Meeting video playback

#### Description
A confirmed screen capture starts, pauses, resumes, stops and the finished clip plays in the media area.

#### Scenario Contract
Prompt: `I want to record my screen during a meeting and then watch that clip back.`

Needs: recording, model-download, permission

Desired user-visible outcome: The capture starts only after the sheet, the label switches between **Recording screen** and **Screen paused**, and the stopped clip plays in the media area.

#### Test Execution
> **Feature File:** [MUE-093](meetings-library/meeting-media.md)
> **Catalog:** [meetings-library/meeting-media.md](../feature-catalog/meetings-library/meeting-media.md)

### MUE-233 | Name a speaker

#### Description
A numbered transcript label takes the fixture person's name from the picker and returns to **Speaker 1** after **Clear name**.

#### Scenario Contract
Prompt: `I want to name the speaker on a transcript line so I can read who said it, then take the name back.`

Needs: model-download

Desired user-visible outcome: The label takes `Captain Teasel` from **Who is this…** and reads **Speaker 1** again after **Clear name**, with the words of the line unchanged.

#### Test Execution
> **Feature File:** [MUE-233](meetings-library/name-a-speaker.md)
> **Catalog:** [meetings-library/name-a-speaker.md](../feature-catalog/meetings-library/name-a-speaker.md)

### MUE-234 | Speaker name suggestions

#### Description
A second import of the same two voices shows one waiting name per voice, the accepted name replaces that label in the transcript and the rejected name leaves its label generic.

#### Scenario Contract
Prompt: `I want muesli to offer a name for a speaker it thinks it knows instead of naming them without asking.`

Needs: model-download

Desired user-visible outcome: The second meeting holds one waiting chip for each taught voice, the accepted name replaces the label of that reader's lines and the rejected name leaves its label generic.

#### Test Execution
> **Feature File:** [MUE-234](meetings-library/speaker-name-suggestions.md)
> **Catalog:** [meetings-library/speaker-name-suggestions.md](../feature-catalog/meetings-library/speaker-name-suggestions.md)

### MUE-235 | Speaker names in exports, summaries and chat

#### Description
A name applied to a speaker label stands in for that label in the copied text, the exported transcript, the summary and a chat source.

#### Scenario Contract
Prompt: `I want the people in this meeting to show by name in everything I read, not as Speaker 1 and Speaker 2.`

Needs: recording, model-download, network-backend, api-key

Desired user-visible outcome: Every reader shows `Captain Teasel` and `Doctor Bramble` where a spoken line carried a numbered label, so none of them left a number in place of a name.

#### Test Execution
> **Feature File:** [MUE-235](meetings-library/speaker-names-in-outputs.md)
> **Catalog:** [meetings-library/speaker-names-in-outputs.md](../feature-catalog/meetings-library/speaker-names-in-outputs.md)

### MUE-236 | Speaker names after a re-transcription

#### Description
A re-transcription keeps a confirmed name on the label that holds its voice and lists the confirmed person whose voice is gone so a reader can hand that person a free label.

#### Scenario Contract
Prompt: `I renamed the speakers of a meeting and I want to run the audio again without losing those names.`

Needs: recording, model-download

Desired user-visible outcome: The run ends with **Re-transcription complete**, one label still reads `Captain Teasel` and choosing a label for the `Doctor Bramble` row names that label and removes the row.

#### Test Execution
> **Feature File:** [MUE-236](meetings-library/re-transcription-speaker-names.md)
> **Catalog:** [meetings-library/re-transcription-speaker-names.md](../feature-catalog/meetings-library/re-transcription-speaker-names.md)

### MUE-237 | Review older meetings for speaker names

#### Description
The one older fixture meeting is offered to the review, a name from the stored voice is accepted and the undo of the review removes it.

#### Scenario Contract
Prompt: `I want muesli to listen again to an older meeting and suggest which person each speaker was.`

Needs: recording, model-download

Desired user-visible outcome: The sheet offers the one older fixture meeting, the run proposes `Captain Teasel` for a label, **Accept** marks the row **Accepted** and **Undo this review** removes the row and returns the sheet to **1 meeting to review.**.

#### Test Execution
> **Feature File:** [MUE-237](meetings-library/older-meeting-speaker-review.md)
> **Catalog:** [meetings-library/older-meeting-speaker-review.md](../feature-catalog/meetings-library/older-meeting-speaker-review.md)

### MUE-238 | People page

#### Description
The page lists the fixture person with one stored voice, its switch shows the same value as the switch in Settings and a cancelled forget dialog leaves the voices in place.

#### Scenario Contract
Prompt: `Show me the voices this Mac remembers and check that the speaker name switches here are the same ones as in Settings.`

Needs: recording, model-download

Desired user-visible outcome: The page lists `Captain Teasel` with one stored voice, **Cancel** on **Forget all voices?** leaves that row in place and the **Name speakers automatically** switch shows the same value here and in **Settings**.

#### Test Execution
> **Feature File:** [MUE-238](meetings-library/people-page.md)
> **Catalog:** [meetings-library/people-page.md](../feature-catalog/meetings-library/people-page.md)

### MUE-239 | Voice samples of a person

#### Description
A confirmed name stores one sample that opens with its meeting, plays its part of the kept recording and goes when **Delete sample** is confirmed.

#### Scenario Contract
Prompt: `I want to hear the voice my Mac kept for a person and remove that sample when I no longer need it.`

Needs: recording, model-download

Desired user-visible outcome: The sample row shows the meeting, the label, a length and a date, the play control plays that part of the recording and **Delete sample** removes the sample and returns to **Voices** without that person. The meeting keeps its transcript and `Captain Teasel` still stands on its `Speaker 1` line.

#### Test Execution
> **Feature File:** [MUE-239](meetings-library/voice-samples.md)
> **Catalog:** [meetings-library/voice-samples.md](../feature-catalog/meetings-library/voice-samples.md)

### MUE-240 | Forget stored voices

#### Description
Forgetting one fixture person's voice takes that person out of **Voices**, takes the name the app set by voice off its label and leaves the confirmed name in place, while the cancelled **Forget all voices** confirmation changes nothing.

#### Scenario Contract
Prompt: `I want muesli to forget the voice it keeps for one of the people in my meetings, and I want to read what clearing every voice would remove before I decide.`

Needs: model-download

Desired user-visible outcome: Both dialogs show the text above and the cancelled **Forget all voices?** dialog changes nothing. **Forget voice** then takes `Captain Teasel` out of **Voices** and the name the app set by voice off its label, while the confirmed name in the earlier import stays.

#### Test Execution
> **Feature File:** [MUE-240](meetings-library/forget-voices.md)
> **Catalog:** [meetings-library/forget-voices.md](../feature-catalog/meetings-library/forget-voices.md)

### MUE-241 | Voice match calibration

#### Description
The Calibration card counts the confirmed samples of two meetings, replays the eight thresholds over them and keeps every name out of the table.

#### Scenario Contract
Prompt: `I want to know how often each voice matching threshold would name my known people right, wrong or not at all.`

Needs: model-download

Desired user-visible outcome: The **Calibration** card shows the sample and meeting counts, the eight threshold rows with the three rate columns, the note under the grid and no name.

#### Test Execution
> **Feature File:** [MUE-241](meetings-library/voice-match-calibration.md)
> **Catalog:** [meetings-library/voice-match-calibration.md](../feature-catalog/meetings-library/voice-match-calibration.md)

### MUE-268 | Today overview

#### Description
The band lists today's fixture recording and the fixture event in time order with the right count line, and the event card runs its join action from the keyboard.

#### Scenario Contract
Prompt: `I want to see everything on my day at the top of my meeting list.`

Needs: recording, calendar-event

Desired user-visible outcome: The **Today** band shows a recorded card and an upcoming card in time order, the count line matches them, a folder without a meeting of today hides the band, and the deleted event leaves the band within a minute.

#### Test Execution
> **Feature File:** [MUE-268](meetings-library/today-overview.md)
> **Catalog:** [meetings-library/today-overview.md](../feature-catalog/meetings-library/today-overview.md)

### MUE-269 | Meetings list keyboard and actions

#### Description
The fixture row moves to a folder and back through the action panel and its shortcut, and Command-J opens and closes the composer, all without the mouse.

#### Scenario Contract
Prompt: `I want to move a meeting into a folder and ask a question without touching the mouse.`

Needs: recording

Desired user-visible outcome: Command-K lists the row's actions with their shortcuts, the panel filters as typed, the move shows **Moved to Lantern Orchard** in the bottom bar and Command-J opens and closes the composer with the typed text kept.

#### Test Execution
> **Feature File:** [MUE-269](meetings-library/meetings-list-keyboard.md)
> **Catalog:** [meetings-library/meetings-list-keyboard.md](../feature-catalog/meetings-library/meetings-list-keyboard.md)

---

## 12. SUMMARIES AND TEMPLATES (`MUE-094..MUE-111`)

### MUE-094 | Meeting notes by a model

#### Description
A finished fixture recording shows model-written notes under **Notes** and **Meeting Summaries** offers an output token limit for the summary.

#### Scenario Contract
Prompt: `I want to record a meeting and see the notes the model writes for it.`

Needs: recording, model-download, network-backend, api-key, permission

Desired user-visible outcome: The finished meeting shows model-written notes with headings under **Notes** and **Advanced** in **Meeting Summaries** offers **Output token limit**.

#### Test Execution
> **Feature File:** [MUE-094](summaries-and-templates/meeting-summary.md)
> **Catalog:** [summaries-and-templates/meeting-summary.md](../feature-catalog/summaries-and-templates/meeting-summary.md)

### MUE-095 | Meeting summary backend

#### Description
Choosing **Ollama** in the **Summary backend** pop-up shows the **Ollama** rows and marks **Ollama** in the **Meetings Backend** submenu.

#### Scenario Contract
Prompt: `I want to switch which service writes my meeting notes and see that the menu bar offers the same list.`

Needs: none

Desired user-visible outcome: The pop-up reads **Ollama**, the section shows **Ollama URL** with `http://localhost:11434` and **Model** with `qwen3.5` and the menu bar submenu marks **Ollama**.

#### Test Execution
> **Feature File:** [MUE-095](summaries-and-templates/summary-backend.md)
> **Catalog:** [summaries-and-templates/summary-backend.md](../feature-catalog/summaries-and-templates/summary-backend.md)

### MUE-096 | Sign in with ChatGPT

#### Description
A successful browser sign-in turns the **Account** row into **Signed in** with a **Sign Out** button and leaves **ChatGPT** as the summary backend.

#### Scenario Contract
Prompt: `I want to sign in to my ChatGPT account so muesli can write meeting notes with it.`

Needs: network-backend

Desired user-visible outcome: The browser reaches the **Signed in to muesli** page and the **Account** row then shows **Signed in** with **Sign Out**, while **Meetings Backend** marks **ChatGPT**.

#### Test Execution
> **Feature File:** [MUE-096](summaries-and-templates/chatgpt-sign-in.md)
> **Catalog:** [summaries-and-templates/chatgpt-sign-in.md](../feature-catalog/summaries-and-templates/chatgpt-sign-in.md)

### MUE-097 | Connect OpenRouter

#### Description
A typed **OpenRouter** key turns the **Account** row into **Connected** with **Manage key** and **Disconnect**, then **Disconnect** clears it again.

#### Scenario Contract
Prompt: `I want to connect muesli to OpenRouter with my own key and then remove it again.`

Needs: api-key

Desired user-visible outcome: The **Account** row shows **Connected** with **Manage key** and **Disconnect** after **Save** and no error note appears.

#### Test Execution
> **Feature File:** [MUE-097](summaries-and-templates/openrouter-connect.md)
> **Catalog:** [summaries-and-templates/openrouter-connect.md](../feature-catalog/summaries-and-templates/openrouter-connect.md)

### MUE-098 | Custom LLM endpoint

#### Description
The **Custom LLM** rows appear, a header row can be added and removed and **Anthropic Messages** swaps both placeholders.

#### Scenario Contract
Prompt: `I want to point meeting notes at my own OpenAI-compatible server and see the fields I must fill.`

Needs: none

Desired user-visible outcome: The six Custom LLM rows appear, a header row can be added and removed and **Anthropic Messages** swaps both placeholders.

#### Test Execution
> **Feature File:** [MUE-098](summaries-and-templates/custom-llm-endpoint.md)
> **Catalog:** [summaries-and-templates/custom-llm-endpoint.md](../feature-catalog/summaries-and-templates/custom-llm-endpoint.md)

### MUE-099 | Ollama and LM Studio servers

#### Description
Both local server rows show their defaults and a re-summary of the fixture recording with **Ollama** finishes without an alert.

#### Scenario Contract
Prompt: `I want to send meeting notes to the Ollama server on my Mac and see the notes it writes.`

Needs: recording, network-backend

Desired user-visible outcome: Both URL rows show their defaults, the meeting menu offers **Use Settings (Ollama)** and the re-summary ends with the notes still under their template headings and no alert.

#### Test Execution
> **Feature File:** [MUE-099](summaries-and-templates/local-llm-servers.md)
> **Catalog:** [summaries-and-templates/local-llm-servers.md](../feature-catalog/summaries-and-templates/local-llm-servers.md)

### MUE-100 | Summary thinking level

#### Description
A level moved on the **Thinking** row shows at once, appears with the same name in the meeting chat model menu and is still there after returning from Chat.

#### Scenario Contract
Prompt: `I want to raise how much the summary model thinks about my meeting notes and see the same level in chat.`

Needs: network-backend

Desired user-visible outcome: The level word moves to **Maximum**, the chat popover shows the same level and the level is still there after returning to Settings.

#### Test Execution
> **Feature File:** [MUE-100](summaries-and-templates/summary-reasoning.md)
> **Catalog:** [summaries-and-templates/summary-reasoning.md](../feature-catalog/summaries-and-templates/summary-reasoning.md)

### MUE-101 | Summary retries

#### Description
The retry field stops at 0 and at 5, names its unit correctly and keeps its value after a restart.

#### Scenario Contract
Prompt: `I want to change how many times a failed meeting summary is tried again.`

Needs: none

Desired user-visible outcome: The field stops at `5` and at `0`, it reads **retry** only at `1` and the value is still there after the restart.

#### Test Execution
> **Feature File:** [MUE-101](summaries-and-templates/summary-retries.md)
> **Catalog:** [summaries-and-templates/summary-retries.md](../feature-catalog/summaries-and-templates/summary-retries.md)

### MUE-102 | Summary output language

#### Description
A new summary of the fixture recording writes its notes in German and leaves the stored transcript in English.

#### Scenario Contract
Prompt: `I want my meeting notes written in another language while the transcript stays as it was.`

Needs: recording, network-backend

Desired user-visible outcome: The notes come back in German and the transcript stays in English.

#### Test Execution
> **Feature File:** [MUE-102](summaries-and-templates/summary-output-language.md)
> **Catalog:** [summaries-and-templates/summary-output-language.md](../feature-catalog/summaries-and-templates/summary-output-language.md)

### MUE-103 | Transcript length guard

#### Description
A new summary of the fixture recording stays inside the set limit and its notes end with one line that counts the characters that were not sent.

#### Scenario Contract
Prompt: `I want to keep a long transcript small before it goes to the model and see what was left out.`

Needs: recording, network-backend

Desired user-visible outcome: The end of the notes holds one line that starts with **Summary made from a capped transcript:** and counts the characters that were not sent.

#### Test Execution
> **Feature File:** [MUE-103](summaries-and-templates/summary-transcript-cap.md)
> **Catalog:** [summaries-and-templates/summary-transcript-cap.md](../feature-catalog/summaries-and-templates/summary-transcript-cap.md)

### MUE-104 | Meeting note templates

#### Description
The default template row holds a chosen built-in template and applying another built-in template to the fixture recording rewrites its notes with the sections of that template.

#### Scenario Contract
Prompt: `I want my meeting notes to follow the sections of a template I choose.`

Needs: recording, network-backend

Desired user-visible outcome: The default row holds the chosen template, the meeting menu lists the built-in templates, applying one changes the notes to its headings and the next run keeps them.

#### Test Execution
> **Feature File:** [MUE-104](summaries-and-templates/meeting-templates.md)
> **Catalog:** [summaries-and-templates/meeting-templates.md](../feature-catalog/summaries-and-templates/meeting-templates.md)

### MUE-105 | Templates manager

#### Description
A new custom template shows in the list, survives a round trip through an exported file and disappears again on delete.

#### Scenario Contract
Prompt: `I want to make my own meeting template and keep a copy of it in a file.`

Needs: none

Desired user-visible outcome: The row appears after **Create template**, the file is written, the import of that same file reports **All templates were already present.** and **Delete** removes the row.

#### Test Execution
> **Feature File:** [MUE-105](summaries-and-templates/templates-manager.md)
> **Catalog:** [summaries-and-templates/templates-manager.md](../feature-catalog/summaries-and-templates/templates-manager.md)

### MUE-106 | Export and import templates

#### Description
A custom template exported to a file comes back when it is imported and a second import replaces a prompt edited after the first import with the exported one.

#### Scenario Contract
Prompt: `I want to export my meeting templates to a file, delete one and then import the file back.`

Needs: none

Desired user-visible outcome: The `Lantern Recap` row returns after the first import and the second import replaces the edited prompt with the exported one.

#### Test Execution
> **Feature File:** [MUE-106](summaries-and-templates/template-export-import.md)
> **Catalog:** [summaries-and-templates/template-export-import.md](../feature-catalog/summaries-and-templates/template-export-import.md)

### MUE-107 | Re-summarize a meeting

#### Description
A saved meeting keeps the template instructions it was summarized with after the template text is edited and the meeting is summarized again.

#### Scenario Contract
Prompt: `I want to summarize my saved meeting again and have it keep the template instructions it was saved with.`

Needs: recording, network-backend, api-key

Desired user-visible outcome: The second summary keeps the stored template instructions, so the notes contain `SNAPSHOT TEMPLATE` and never `EDITED TEMPLATE`.

#### Test Execution
> **Feature File:** [MUE-107](summaries-and-templates/resummarize.md)
> **Catalog:** [summaries-and-templates/resummarize.md](../feature-catalog/summaries-and-templates/resummarize.md)

### MUE-108 | Claude Code summaries

#### Description
A saved meeting receives new notes from Claude Code while the Account row shows a connected sign-in.

#### Scenario Contract
Prompt: `I want to write new meeting notes with the Claude Code setup that is already signed in on this Mac.`

Needs: recording, network-backend

Desired user-visible outcome: The notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.

#### Test Execution
> **Feature File:** [MUE-108](summaries-and-templates/claude-code-backend.md)
> **Catalog:** [summaries-and-templates/claude-code-backend.md](../feature-catalog/summaries-and-templates/claude-code-backend.md)

### MUE-109 | Anthropic API summaries

#### Description
A saved meeting receives new notes through the Anthropic Messages API after the key is saved.

#### Scenario Contract
Prompt: `I want to regenerate my meeting notes with my Anthropic API key.`

Needs: recording, network-backend, api-key

Desired user-visible outcome: The notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.

#### Test Execution
> **Feature File:** [MUE-109](summaries-and-templates/anthropic-api.md)
> **Catalog:** [summaries-and-templates/anthropic-api.md](../feature-catalog/summaries-and-templates/anthropic-api.md)

### MUE-110 | OpenAI API summaries

#### Description
A saved meeting receives new notes through the OpenAI Responses API after the key is saved.

#### Scenario Contract
Prompt: `I want to regenerate my meeting notes with my OpenAI API key.`

Needs: recording, network-backend, api-key

Desired user-visible outcome: The notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.

#### Test Execution
> **Feature File:** [MUE-110](summaries-and-templates/openai-api.md)
> **Catalog:** [summaries-and-templates/openai-api.md](../feature-catalog/summaries-and-templates/openai-api.md)

### MUE-111 | On-device summary model

#### Description
A saved meeting receives new notes from a downloaded Gemma 4 model while the on-device backend is selected.

#### Scenario Contract
Prompt: `I want to regenerate my meeting notes with the Gemma model that runs on this Mac.`

Needs: recording, model-download

Desired user-visible outcome: The notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.

#### Test Execution
> **Feature File:** [MUE-111](summaries-and-templates/on-device-summary-model.md)
> **Catalog:** [summaries-and-templates/on-device-summary-model.md](../feature-catalog/summaries-and-templates/on-device-summary-model.md)

---

## 13. MEETING CHAT (`MUE-112..MUE-121`)

### MUE-112 | Chat about meetings

#### Description
Two questions about the fixture recording are sent, a progress line shows while each runs and an answer appears under each question.

#### Scenario Contract
Prompt: `I want to ask a question about my recorded meeting and see the answer under it.`

Needs: recording, network-backend

Desired user-visible outcome: Each of the two questions shows as a message and answer text shows under it, and the first answer is still shown after the second send.

#### Test Execution
> **Feature File:** [MUE-112](meeting-chat/meeting-chat.md)
> **Catalog:** [meeting-chat/meeting-chat.md](../feature-catalog/meeting-chat/meeting-chat.md)

### MUE-113 | Chat scope

#### Description
Cancel leaves the earlier scope unchanged and Apply then narrows the composer to the ticked meeting and the chosen dates.

#### Scenario Contract
Prompt: `I want to limit a chat to one meeting and a date range.`

Needs: recording

Desired user-visible outcome: Cancel leaves the earlier scope in place and Apply narrows the composer to the ticked meeting and the chosen dates.

#### Test Execution
> **Feature File:** [MUE-113](meeting-chat/chat-scope.md)
> **Catalog:** [meeting-chat/chat-scope.md](../feature-catalog/meeting-chat/chat-scope.md)

### MUE-114 | Chat citations

#### Description
A marker in the answer and a row in the source list both open the cited excerpt, and **Open in meeting** shows that passage in the meeting.

#### Scenario Contract
Prompt: `I want to see where an answer comes from and open that part of the meeting.`

Needs: recording, network-backend

Desired user-visible outcome: A marker and a list row both open the cited excerpt, and **Open in meeting** opens the meeting at that passage with a way back to the chat.

#### Test Execution
> **Feature File:** [MUE-114](meeting-chat/chat-citations.md)
> **Catalog:** [meeting-chat/chat-citations.md](../feature-catalog/meeting-chat/chat-citations.md)

### MUE-115 | Chat attachments

#### Description
One picked file shows one chip with its name, kind and size, a second pick of the same file adds no chip and the x removes it.

#### Scenario Contract
Prompt: `I want to attach a file to my question and check that the original stays where it is.`

Needs: none

Desired user-visible outcome: One picked file shows one chip with its name, kind and size, a second pick of the same file adds no second chip and the x removes the chip.

#### Test Execution
> **Feature File:** [MUE-115](meeting-chat/chat-attachments.md)
> **Catalog:** [meeting-chat/chat-attachments.md](../feature-catalog/meeting-chat/chat-attachments.md)

### MUE-116 | Chat model choice

#### Description
A model chosen in the composer footer is ticked in the menu, shows in the footer and shows in the same setting in **Settings**.

#### Scenario Contract
Prompt: `I want to choose which model answers my meeting chats and summaries.`

Needs: none

Desired user-visible outcome: The chosen row carries the tick, the footer shows a new model name and the **Model** popup in **Settings** shows the same label as that row.

#### Test Execution
> **Feature File:** [MUE-116](meeting-chat/chat-model-picker.md)
> **Catalog:** [meeting-chat/chat-model-picker.md](../feature-catalog/meeting-chat/chat-model-picker.md)

### MUE-117 | Chat quick actions

#### Description
A prepared question chosen from the plus menu appears in the composer and stays unsent.

#### Scenario Contract
Prompt: `I want to drop a prepared question into the chat box and read it before I send anything.`

Needs: none

Desired user-visible outcome: The composer holds the prepared decisions question, the caret sits in it and no message is sent.

#### Test Execution
> **Feature File:** [MUE-117](meeting-chat/chat-quick-actions.md)
> **Catalog:** [meeting-chat/chat-quick-actions.md](../feature-catalog/meeting-chat/chat-quick-actions.md)

### MUE-118 | Chat library and document tools

#### Description
A general chat reaches the fixture recording through a history search step and answers from it.

#### Scenario Contract
Prompt: `I want to ask my chat about a meeting without attaching that meeting first.`

Needs: recording, network-backend

Desired user-visible outcome: A completed **Search history** step appears under the answer and the answer repeats a fact from the fixture recording.

#### Test Execution
> **Feature File:** [MUE-118](meeting-chat/chat-tools.md)
> **Catalog:** [meeting-chat/chat-tools.md](../feature-catalog/meeting-chat/chat-tools.md)

### MUE-119 | Export a chat answer

#### Description
The clipboard keeps the answer alone and the exported Markdown file keeps the question, the provider, the model and the numbered sources.

#### Scenario Contract
Prompt: `I want to copy one answer and also save it as a file with its sources.`

Needs: recording, network-backend

Desired user-visible outcome: The clipboard holds the answer without a source list and the saved Markdown file holds the question, the provider, the model and the numbered sources.

#### Test Execution
> **Feature File:** [MUE-119](meeting-chat/chat-export.md)
> **Catalog:** [meeting-chat/chat-export.md](../feature-catalog/meeting-chat/chat-export.md)

### MUE-120 | Chat passage retrieval

#### Description
A Dutch question returns an answer built on the budget passage and lists that passage as a numbered source.

#### Scenario Contract
Prompt: `I want to ask about the budget in Dutch and still get the right part of my meeting back.`

Needs: recording, network-backend

Desired user-visible outcome: The Dutch question is answered from the budget passage and that passage is listed as a numbered source.

#### Test Execution
> **Feature File:** [MUE-120](meeting-chat/chat-retrieval.md)
> **Catalog:** [meeting-chat/chat-retrieval.md](../feature-catalog/meeting-chat/chat-retrieval.md)

### MUE-121 | Chat sessions

#### Description
A chat is listed, renamed to `Lantern check-in`, reopened with its question and answer and removed from the list.

#### Scenario Contract
Prompt: `I want to find an old chat again, give it a better name and remove one I no longer need.`

Needs: recording, network-backend

Desired user-visible outcome: The chat is listed, renamed to `Lantern check-in`, reopened with its question and answer and then removed after **Delete**.

#### Test Execution
> **Feature File:** [MUE-121](meeting-chat/chat-sessions.md)
> **Catalog:** [meeting-chat/chat-sessions.md](../feature-catalog/meeting-chat/chat-sessions.md)

---

## 14. DICTIONARY (`MUE-122..MUE-132`)

### MUE-122 | Dictionary in meeting transcripts

#### Description
A meeting recorded with the entry `lantern` shows `lantern frame` in a live caption and in the finished transcript while the speaker and the time of each line stay where they were.

#### Scenario Contract
Prompt: `I want the words my meetings get wrong fixed in the captions and in the transcript.`

Needs: recording, model-download, permission

Desired user-visible outcome: The live caption and the finished transcript both read `lantern frame` or `lantern frames` where the audio said the lanterns and each entry keeps its speaker and its time.

#### Test Execution
> **Feature File:** [MUE-122](dictionary/meeting-custom-words.md)
> **Catalog:** [dictionary/meeting-custom-words.md](../feature-catalog/dictionary/meeting-custom-words.md)

### MUE-123 | Vocabulary prompt for meeting models

#### Description
A meeting recorded with a Whisper meeting model and the entry `vel more` in the dictionary spells the product `Velmoor` in the finished transcript.

#### Scenario Contract
Prompt: `I want my Whisper meeting model to know the names my meetings use.`

Needs: recording, model-download, permission

Desired user-visible outcome: The finished transcript of the Whisper meeting spells the product `Velmoor` in every line that mentions it.

#### Test Execution
> **Feature File:** [MUE-123](dictionary/whisper-meeting-vocabulary.md)
> **Catalog:** [dictionary/whisper-meeting-vocabulary.md](../feature-catalog/dictionary/whisper-meeting-vocabulary.md)

### MUE-124 | Dictionary screen

#### Description
Two words added on the **Dictionary** page can be tagged, sorted, searched and filtered while the count label follows each change.

#### Scenario Contract
Prompt: `I want to sort and filter my dictionary so I can find one word quickly.`

Needs: none

Desired user-visible outcome: Both rows carry the text you typed with the `lantern` tag on the `vel more` row and each of the sort, search and tag controls changes the list as listed.

#### Test Execution
> **Feature File:** [MUE-124](dictionary/dictionary-screen.md)
> **Catalog:** [dictionary/dictionary-screen.md](../feature-catalog/dictionary/dictionary-screen.md)

### MUE-125 | Custom word matching

#### Description
The finished transcript of a meeting recorded with these two entries reads `lantern frame` and `south walk` where the audio said the lanterns and the south path.

#### Scenario Contract
Prompt: `I want my dictionary to fix the same words every time I record a meeting.`

Needs: recording, model-download, permission

Desired user-visible outcome: The transcript reads `lantern frame` or `lantern frames` where the audio said the lanterns and reads `south walk` where the audio said the south path.

#### Test Execution
> **Feature File:** [MUE-125](dictionary/word-matching.md)
> **Catalog:** [dictionary/word-matching.md](../feature-catalog/dictionary/word-matching.md)

### MUE-126 | Matching threshold

#### Description
A typed `99` lands on `95`, a typed `10` lands on `70` and the saved word shows the percentage that was kept.

#### Scenario Contract
Prompt: `I want to set how close a word has to be before my dictionary replaces it.`

Needs: none

Desired user-visible outcome: Typing `99` leaves `95` in the field, typing `10` leaves `70` and the saved row shows `90%`.

#### Test Execution
> **Feature File:** [MUE-126](dictionary/matching-threshold.md)
> **Catalog:** [dictionary/matching-threshold.md](../feature-catalog/dictionary/matching-threshold.md)

### MUE-127 | Word replacements

#### Description
A replacement typed into a saved word stays in place after a dictionary file that has no replacement for that word is imported.

#### Scenario Contract
Prompt: `I want the replacement I typed to survive when I import an older copy of my dictionary.`

Needs: none

Desired user-visible outcome: The row still holds `lantern frame` after the import and the alert says all dictionary entries were already present.

#### Test Execution
> **Feature File:** [MUE-127](dictionary/replacements.md)
> **Catalog:** [dictionary/replacements.md](../feature-catalog/dictionary/replacements.md)

### MUE-128 | Import and export the dictionary

#### Description
A save writes a JSON file that holds every word, and importing it after one word is deleted restores that word and reports one new entry.

#### Scenario Contract
Prompt: `I want to save my dictionary to a file and load it back so a word I removed returns.`

Needs: none

Desired user-visible outcome: The file lands in the chosen folder, the export alert names the number of entries and the import restores `Velmoor` with a report of one new entry.

#### Test Execution
> **Feature File:** [MUE-128](dictionary/dictionary-import-export.md)
> **Catalog:** [dictionary/dictionary-import-export.md](../feature-catalog/dictionary/dictionary-import-export.md)

### MUE-129 | Word suggestions from corrections

#### Description
A correction made after one dictation shows on the card and in **Suggested Corrections**, and **Add** stores it as the newest word.

#### Scenario Contract
Prompt: `I want muesli to notice the word I keep fixing after a dictation and add it to my dictionary in one click.`

Needs: recording, permission, model-download

Desired user-visible outcome: The card offers the corrected pair, the section lists that pair and **Add** leaves a new row with `Velmoor` in **Replace with** at the top of **Recently added**.

#### Test Execution
> **Feature File:** [MUE-129](dictionary/dictionary-suggestions.md)
> **Catalog:** [dictionary/dictionary-suggestions.md](../feature-catalog/dictionary/dictionary-suggestions.md)

### MUE-130 | Dictionary search, sort and filters

#### Description
A search for `lantern` leaves the two fixture rows, the sort pickers order them in opposite ways and the replacement filter hides both until the filters are cleared.

#### Scenario Contract
Prompt: `I want to narrow my dictionary to a few words and change the order they appear in.`

Needs: none

Desired user-visible outcome: The search leaves exactly the two fixture rows, the two sort choices order them in opposite ways, **Plain words** hides both and **Clear filters** brings the whole list back.

#### Test Execution
> **Feature File:** [MUE-130](dictionary/dictionary-search-sort.md)
> **Catalog:** [dictionary/dictionary-search-sort.md](../feature-catalog/dictionary/dictionary-search-sort.md)

### MUE-131 | Dictionary tags

#### Description
A tag added to the fixture word shows as a chip on its row and the tag filter then shows only that word.

#### Scenario Contract
Prompt: `I want to tag a word in my dictionary and then see only the words with that tag.`

Needs: none

Desired user-visible outcome: The chip shows on the row and the tag filter leaves only `Velmoor`.

#### Test Execution
> **Feature File:** [MUE-131](dictionary/dictionary-tags.md)
> **Catalog:** [dictionary/dictionary-tags.md](../feature-catalog/dictionary/dictionary-tags.md)

### MUE-132 | Dictionary bulk actions

#### Description
Two selected fixture words take one tag, the count follows a filter and the delete dialog removes both after it names them.

#### Scenario Contract
Prompt: `I want to tag several dictionary words at once and then delete them together.`

Needs: none

Desired user-visible outcome: One tag lands on two selected words, the count drops to one while a filter hides a row and the confirmation deletes both fixture rows.

#### Test Execution
> **Feature File:** [MUE-132](dictionary/dictionary-bulk-actions.md)
> **Catalog:** [dictionary/dictionary-bulk-actions.md](../feature-catalog/dictionary/dictionary-bulk-actions.md)

---

## 15. TRANSCRIPT CLEANUP (`MUE-133..MUE-140`)

### MUE-133 | AI transcript cleanup

#### Description
A dictation with a spoken correction is inserted as a cleaned sentence without that correction once **AI transcript cleanup** is on.

#### Scenario Contract
Prompt: `I want the words I dictate to come out clean, without the correction I say out loud.`

Needs: recording, model-download, permission

Desired user-visible outcome: The switch stays on and the second insertion drops `scratch that` and the dropped choice.

#### Test Execution
> **Feature File:** [MUE-133](transcript-cleanup/transcript-cleanup.md)
> **Catalog:** [transcript-cleanup/transcript-cleanup.md](../feature-catalog/transcript-cleanup/transcript-cleanup.md)

### MUE-134 | Filler word removal

#### Description
A dictated sentence with spoken fillers is inserted without `uh`, `um` or `hmm` and with a capital first letter.

#### Scenario Contract
Prompt: `I want to dictate a sentence with filler sounds and see them disappear from the text.`

Needs: recording, permission

Desired user-visible outcome: The inserted sentence holds no `uh`, `um` or `hmm` and starts with a capital letter.

#### Test Execution
> **Feature File:** [MUE-134](transcript-cleanup/filler-words.md)
> **Catalog:** [transcript-cleanup/filler-words.md](../feature-catalog/transcript-cleanup/filler-words.md)

### MUE-135 | Cleanup prompts manager

#### Description
A duplicated preset becomes the active **Cleanup preset**, shows its text in the settings preview and is removed without touching the built-in preset.

#### Scenario Contract
Prompt: `I want to keep my own cleanup instructions as a preset I can pick and remove later.`

Needs: model-download

Desired user-visible outcome: The duplicated preset is renamed, marked **Active**, shown in the **Cleanup preset** row and deleted again.

#### Test Execution
> **Feature File:** [MUE-135](transcript-cleanup/cleanup-prompts.md)
> **Catalog:** [transcript-cleanup/cleanup-prompts.md](../feature-catalog/transcript-cleanup/cleanup-prompts.md)

### MUE-136 | Cleanup model source

#### Description
The selected cleanup model is marked **Cleanup Active** in the **Cleanup** category and any **Update** offer names the download size and the model it keeps running.

#### Scenario Contract
Prompt: `I want to see which cleanup model my dictations use and whether a newer build is waiting.`

Needs: model-download

Desired user-visible outcome: The selected model's card is marked **Cleanup Active** and, if an **Update** is offered, its prompt names a download size and keeps the current model until the update finishes.

#### Test Execution
> **Feature File:** [MUE-136](transcript-cleanup/cleanup-source.md)
> **Catalog:** [transcript-cleanup/cleanup-source.md](../feature-catalog/transcript-cleanup/cleanup-source.md)

### MUE-137 | On-device cleanup model

#### Description
The **muesli Cleanup Lite** card turns to **Cleanup Active**, the **Cleanup model** row follows it and a dictation is cleaned after the files load.

#### Scenario Contract
Prompt: `I want to pick a downloaded cleanup model and see it clean my dictation.`

Needs: model-download, recording, permission

Desired user-visible outcome: The card turns to **Cleanup Active**, the settings row follows it and the dictation drops `scratch that` and the dropped choice.

#### Test Execution
> **Feature File:** [MUE-137](transcript-cleanup/on-device-cleanup-model.md)
> **Catalog:** [transcript-cleanup/on-device-cleanup-model.md](../feature-catalog/transcript-cleanup/on-device-cleanup-model.md)

### MUE-138 | Cleanup thinking level

#### Description
The **Thinking** row shows the levels of the selected OpenAI model, keeps **High** across a model switch and cleanup still returns a cleaned reply.

#### Scenario Contract
Prompt: `I want to raise the thinking level for my cleanup model and still get clean text.`

Needs: recording, network-backend, api-key, permission

Desired user-visible outcome: The **Thinking** row shows **High**, hides for **Chat Latest (Instant)**, returns as **High** and the dictation is cleaned.

#### Test Execution
> **Feature File:** [MUE-138](transcript-cleanup/cleanup-thinking.md)
> **Catalog:** [transcript-cleanup/cleanup-thinking.md](../feature-catalog/transcript-cleanup/cleanup-thinking.md)

### MUE-139 | Per-app dictation formatting

#### Description
The TextEdit insertion starts with a lowercase `i` and no final period, while the Notes insertion keeps the capital `I`.

#### Scenario Contract
Prompt: `I want one app to write my dictation in lowercase and leave the other apps alone.`

Needs: recording, permission

Desired user-visible outcome: The TextEdit insertion starts with a lowercase `i`, ends without a period and the Notes insertion keeps the capital `I`.

#### Test Execution
> **Feature File:** [MUE-139](transcript-cleanup/app-formatting.md)
> **Catalog:** [transcript-cleanup/app-formatting.md](../feature-catalog/transcript-cleanup/app-formatting.md)

### MUE-140 | Formatting by app settings

#### Description
A TextEdit rule takes the **Lowercase chat** template, shows its preview, saves a named template and removes it again.

#### Scenario Contract
Prompt: `I want to give one app a lowercase writing style and keep that style as a template I can reuse.`

Needs: none

Desired user-visible outcome: The TextEdit rule takes **Lowercase chat**, the preview follows it and `Lantern style` can be saved and removed.

#### Test Execution
> **Feature File:** [MUE-140](transcript-cleanup/app-formatting-settings.md)
> **Catalog:** [transcript-cleanup/app-formatting-settings.md](../feature-catalog/transcript-cleanup/app-formatting-settings.md)

---

## 16. SEARCH AND INSIGHTS (`MUE-141..MUE-148`)

### MUE-141 | Global search panel

#### Description
A two-word query shows the fixture meeting in any word order and the same words in quotes show no match.

#### Scenario Contract
Prompt: `I want to find the meeting where we talked about the Kestrelite frames and the south path.`

Needs: recording

Desired user-visible outcome: The two-word query shows the fixture meeting, the same words inside quote marks show no match and the command reports exit status 0 with a row in `data`.

#### Test Execution
> **Feature File:** [MUE-141](search-and-insights/global-search.md)
> **Catalog:** [search-and-insights/global-search.md](../feature-catalog/search-and-insights/global-search.md)

### MUE-142 | Search results view

#### Description
A dictation match and a meeting match for one search word are both visible and both open their record.

#### Scenario Contract
Prompt: `I want to search my dictations and my meetings for one word and open what I find.`

Needs: recording, permission

Desired user-visible outcome: The dictation copy carries the dictated text and selecting the meeting row opens that meeting page.

#### Test Execution
> **Feature File:** [MUE-142](search-and-insights/search-results.md)
> **Catalog:** [search-and-insights/search-results.md](../feature-catalog/search-and-insights/search-results.md)

### MUE-143 | Timeline

#### Description
The list shows both fixture records by day, each of the three controls narrows it and Return opens the meeting.

#### Scenario Contract
Prompt: `I want to see everything I recorded in one list and narrow it down to one word or one day.`

Needs: recording

Desired user-visible outcome: The list groups the fixture records by day, each of the three controls narrows it and Return opens the meeting. The fixture meeting stays listed while it falls inside the chosen range.

#### Test Execution
> **Feature File:** [MUE-143](search-and-insights/timeline.md)
> **Catalog:** [search-and-insights/timeline.md](../feature-catalog/search-and-insights/timeline.md)

### MUE-144 | Insights

#### Description
Every panel renders from local history and the range picker and the activity metric each change what they control.

#### Scenario Contract
Prompt: `I want to see my totals and my daily activity and then look at the last thirty days instead.`

Needs: recording

Desired user-visible outcome: Every panel fills from local history and both the range picker and the **Meetings** metric change the figures they control.

#### Test Execution
> **Feature File:** [MUE-144](search-and-insights/insights.md)
> **Catalog:** [search-and-insights/insights.md](../feature-catalog/search-and-insights/insights.md)

### MUE-145 | Share insights

#### Description
The share card repeats the Insights figures and both actions confirm themselves.

#### Scenario Contract
Prompt: `I want to save a picture of my activity numbers to show someone.`

Needs: recording

Desired user-visible outcome: The card repeats the Insights figures and both copy and save report their confirmation.

#### Test Execution
> **Feature File:** [MUE-145](search-and-insights/insights-share.md)
> **Catalog:** [search-and-insights/insights-share.md](../feature-catalog/search-and-insights/insights-share.md)

### MUE-146 | Word analytics

#### Description
The analytics switch holds its new value and the local dictated word total rises by the words of one dictation.

#### Scenario Contract
Prompt: `I want to stop the anonymous analytics and still see my dictated word count go up.`

Needs: recording, permission

Desired user-visible outcome: The switch keeps its new value and the dictated word total rises by about the words of the dictation.

#### Test Execution
> **Feature File:** [MUE-146](search-and-insights/word-analytics.md)
> **Catalog:** [search-and-insights/word-analytics.md](../feature-catalog/search-and-insights/word-analytics.md)

### MUE-147 | Insights word analysis

#### Description
The meeting cloud carries the fixture content words and no label, and the Dutch question is answered from the fixture meeting.

#### Scenario Contract
Prompt: `I want to see which words come up most in my meetings and then ask about them in Dutch.`

Needs: recording, network-backend, api-key

Desired user-visible outcome: The meeting cloud holds the fixture content words with no label and the Dutch question is answered from the fixture meeting.

#### Test Execution
> **Feature File:** [MUE-147](search-and-insights/insights-word-analysis.md)
> **Catalog:** [search-and-insights/insights-word-analysis.md](../feature-catalog/search-and-insights/insights-word-analysis.md)

### MUE-148 | Contribution milestone prompt

#### Description
The dashboard shows no milestone alert below the next milestone and keeps counting the dictated words.

#### Scenario Contract
Prompt: `I want to be sure the app does not ask me for anything until I have actually reached a milestone.`

Needs: recording, permission

Desired user-visible outcome: No alert appears below the next milestone and the all-time word total rises by the words of the dictation.

#### Test Execution
> **Feature File:** [MUE-148](search-and-insights/contribution-milestone.md)
> **Catalog:** [search-and-insights/contribution-milestone.md](../feature-catalog/search-and-insights/contribution-milestone.md)

---

## 17. SCREEN MEMORY (`MUE-149..MUE-160`)

### MUE-149 | Time Turner screen history

#### Description
Each tab switches its pane and the day strip moves one day at a time, with the pause button swapping to resume and back.

#### Scenario Contract
Prompt: `I want to open my screen history, look at yesterday and then pause and resume it.`

Needs: permission

Desired user-visible outcome: Each tab switches its pane, the day strip leaves the **To-dos** tab, the day buttons stop at today and **Pause** swaps with **Resume**.

#### Test Execution
> **Feature File:** [MUE-149](screen-memory/time-turner.md)
> **Catalog:** [screen-memory/time-turner.md](../feature-catalog/screen-memory/time-turner.md)

### MUE-150 | Memory explorer

#### Description
Dragging the track and the moment buttons change the shown screenshot and the expanded window lists the text captured with it.

#### Scenario Contract
Prompt: `I want to move through the screenshots of today and read the text that was captured with one of them.`

Needs: permission

Desired user-visible outcome: The track and the moment buttons change the shown screenshot, the explorer opens in its own window and the **Captured text** panel lists the text of the selected moment.

#### Test Execution
> **Feature File:** [MUE-150](screen-memory/memory-explorer.md)
> **Catalog:** [screen-memory/memory-explorer.md](../feature-catalog/screen-memory/memory-explorer.md)

### MUE-151 | Daily recaps

#### Description
A generated recap shows its three sections with source buttons and the copy action puts the prose on the clipboard.

#### Scenario Contract
Prompt: `I want a summary of my day from my screen history and I want to copy it into a note.`

Needs: network-backend

Desired user-visible outcome: The recap appears under a heading for each section that has findings, with its source buttons, and the pasted text holds the prose without screenshot references or model details.

#### Test Execution
> **Feature File:** [MUE-151](screen-memory/time-turner-recaps.md)
> **Catalog:** [screen-memory/time-turner-recaps.md](../feature-catalog/screen-memory/time-turner-recaps.md)

### MUE-152 | Recap to-dos

#### Description
A recap follow-up becomes a to-do whose bell menu sets and clears a reminder, whose trash button asks before it deletes and whose circle completes it.

#### Scenario Contract
Prompt: `I want to set a reminder on the follow-up from my recap and then clear it again.`

Needs: none

Desired user-visible outcome: The follow-up appears as a to-do, the bell menu adds and clears a reminder line, the trash button asks before it deletes and the circle completes the row.

#### Test Execution
> **Feature File:** [MUE-152](screen-memory/time-turner-todos.md)
> **Catalog:** [screen-memory/time-turner-todos.md](../feature-catalog/screen-memory/time-turner-todos.md)

### MUE-153 | Time Turner settings

#### Description
The gear opens a sheet with the capture, exclusion and storage rows and a changed switch stays changed after the sheet is reopened.

#### Scenario Contract
Prompt: `I want to look at the screen history settings and turn off the pause while I am away.`

Needs: permission

Desired user-visible outcome: The sheet shows the capture, exclusion and storage rows, the changed switch is still off after the sheet is reopened and the switch then returns to on.

#### Test Execution
> **Feature File:** [MUE-153](screen-memory/time-turner-settings.md)
> **Catalog:** [screen-memory/time-turner-settings.md](../feature-catalog/screen-memory/time-turner-settings.md)

### MUE-154 | Screenshot retention

#### Description
A lower history limit asks for confirmation, shows the new value and leaves today's captures in place.

#### Scenario Contract
Prompt: `I want to shorten how long my searchable screen history is kept and see that today's screenshots stay.`

Needs: permission

Desired user-visible outcome: A lower history limit asks for confirmation, the new value shows after it and today's captures are still listed.

#### Test Execution
> **Feature File:** [MUE-154](screen-memory/time-turner-retention.md)
> **Catalog:** [screen-memory/time-turner-retention.md](../feature-catalog/screen-memory/time-turner-retention.md)

### MUE-155 | Screen history capture

#### Description
A window with the word Velmoor in it is captured within one interval and a search for that word returns the capture.

#### Scenario Contract
Prompt: `I want to see what my screen looked like a few minutes ago and find the word Velmoor in it.`

Needs: permission

Desired user-visible outcome: The TextEdit window has a capture in today's history after the wait and the search for `Velmoor` lists that capture.

#### Test Execution
> **Feature File:** [MUE-155](screen-memory/screen-history-capture.md)
> **Catalog:** [screen-memory/screen-history-capture.md](../feature-catalog/screen-memory/screen-history-capture.md)

### MUE-156 | Vidshot capture

#### Description
A picked window records with narration and the finished capture shows up as a new Vidshot with a ready notice.

#### Scenario Contract
Prompt: `I want to record one window while I talk, then find the recording later.`

Needs: permission

Desired user-visible outcome: The picked window records with narration and the finished capture opens from a new row in **Vidshots** after a **Vidshot ready** card.

#### Test Execution
> **Feature File:** [MUE-156](screen-memory/vidshot-capture.md)
> **Catalog:** [screen-memory/vidshot-capture.md](../feature-catalog/screen-memory/vidshot-capture.md)

### MUE-157 | Vidshot gallery

#### Description
A saved capture opens from the list with its video, its narration transcript and a working copy action.

#### Scenario Contract
Prompt: `I want to open one of my saved screen recordings and read what I said over it.`

Needs: permission

Desired user-visible outcome: The saved capture opens with its video, its narration transcript and the copy buttons and **Context** reports **Copied**.

#### Test Execution
> **Feature File:** [MUE-157](screen-memory/vidshot-gallery.md)
> **Catalog:** [screen-memory/vidshot-gallery.md](../feature-catalog/screen-memory/vidshot-gallery.md)

### MUE-158 | Draw on a capture

#### Description
Ink follows the pointer over the recorded window, Command-Z removes the last line and the saved capture lists the mark.

#### Scenario Contract
Prompt: `I want to draw on the window while I record it and point at the spot I am describing.`

Needs: permission

Desired user-visible outcome: A line follows the pointer over the window while Shift is held, Command-Z clears the last line and the saved capture lists a mark for the line that was kept.

#### Test Execution
> **Feature File:** [MUE-158](screen-memory/vidshot-annotation.md)
> **Catalog:** [screen-memory/vidshot-annotation.md](../feature-catalog/screen-memory/vidshot-annotation.md)

### MUE-159 | Scheduled recaps

#### Description
The automatic recap mode and hour stay as chosen after the settings are reopened and the hour row follows the mode.

#### Scenario Contract
Prompt: `I want a daily recap written for me at a fixed hour without asking for it.`

Needs: permission, network-backend

Desired user-visible outcome: The **Generate at** row hides for **Off**, shows `18:00` after **Current day** and the reopened settings keep that mode and the hour picked in step 7.

#### Test Execution
> **Feature File:** [MUE-159](screen-memory/recap-schedule.md)
> **Catalog:** [screen-memory/recap-schedule.md](../feature-catalog/screen-memory/recap-schedule.md)

### MUE-160 | Excluded apps

#### Description
The frontmost app joins the exclusion list from the menu bar, shows under **Excluded apps** and stops adding captures while it is listed.

#### Scenario Contract
Prompt: `I want to keep one app out of my screen history and see that it is on the skip list.`

Needs: permission

Desired user-visible outcome: The menu item adds TextEdit to **Excluded apps** and the read after that holds no new TextEdit capture.

#### Test Execution
> **Feature File:** [MUE-160](screen-memory/time-turner-exclusions.md)
> **Catalog:** [screen-memory/time-turner-exclusions.md](../feature-catalog/screen-memory/time-turner-exclusions.md)

---

## 18. TYPING SUGGESTIONS (`MUE-161..MUE-165`)

### MUE-161 | Inline typing suggestions

#### Description
A suggestion shows as grey text after the caret, Tab inserts all of it and Option-Right inserts one word.

#### Scenario Contract
Prompt: `I want the app to offer the rest of my sentence while I type and take it with one key.`

Needs: model-download

Desired user-visible outcome: Grey text follows the caret after a space, Tab inserts all of it, Option-Right inserts one word, a typed letter replaces what is left and the **Timeline** shows the accepted words under a **COTYPIST** badge.

#### Test Execution
> **Feature File:** [MUE-161](typing-suggestions/cotypist-suggestions.md)
> **Catalog:** [typing-suggestions/cotypist-suggestions.md](../feature-catalog/typing-suggestions/cotypist-suggestions.md)

### MUE-162 | Suggestion model

#### Description
Choosing the second downloaded model moves the active state in the model list and in Settings and suggestions still arrive.

#### Scenario Contract
Prompt: `I want to try the other typeahead model and check that the app still suggests words with it.`

Needs: model-download

Desired user-visible outcome: The active badge and the **Model** row both move to **Qwen 3.5 2B** and a suggestion still appears when you type.

#### Test Execution
> **Feature File:** [MUE-162](typing-suggestions/cotypist-engine.md)
> **Catalog:** [typing-suggestions/cotypist-engine.md](../feature-catalog/typing-suggestions/cotypist-engine.md)

### MUE-163 | Add the Cotypist input source

#### Description
Turning the switch on opens the setup guide and adding the input source finishes setup without another click.

#### Scenario Contract
Prompt: `I want to add the Cotypist input source so the suggestions start working on this Mac.`

Needs: model-download

Desired user-visible outcome: The switch opens the guide, adding the input source finishes setup without another click and typing afterwards shows grey text.

#### Test Execution
> **Feature File:** [MUE-163](typing-suggestions/cotypist-setup.md)
> **Catalog:** [typing-suggestions/cotypist-setup.md](../feature-catalog/typing-suggestions/cotypist-setup.md)

### MUE-164 | Keep suggestions quiet in apps

#### Description
An app on the quiet list gets no suggestion and gets suggestions again once its chip is removed.

#### Scenario Contract
Prompt: `I want to stop the suggestions in one app and get them back when I remove that app from the list.`

Needs: model-download

Desired user-visible outcome: No grey text shows in TextEdit while its chip is on the list and grey text returns once the chip is removed.

#### Test Execution
> **Feature File:** [MUE-164](typing-suggestions/cotypist-quiet-apps.md)
> **Catalog:** [typing-suggestions/cotypist-quiet-apps.md](../feature-catalog/typing-suggestions/cotypist-quiet-apps.md)

### MUE-165 | Suggestion length and frequency

#### Description
The length setting caps the ghost at one word or lets it grow past it and the pause switch stops suggestions inside a word.

#### Scenario Contract
Prompt: `I want to choose how long the suggestions are and how often they appear.`

Needs: model-download

Desired user-visible outcome: The ghost is one word under **One word**, grows past the first word under **Up to a sentence**, the frequency row keeps the value you set and **Finish half-typed words** off removes **Pause before completing** and stops the ghost inside a word.

#### Test Execution
> **Feature File:** [MUE-165](typing-suggestions/cotypist-shaping.md)
> **Catalog:** [typing-suggestions/cotypist-shaping.md](../feature-catalog/typing-suggestions/cotypist-shaping.md)

---

## 19. COMPUTER USE (`MUE-166..MUE-175`)

### MUE-166 | Computer use agent

#### Description
A spoken two-line typing command reaches TextEdit and ends on Done while a second run ends as soon as the stop control is clicked.

#### Scenario Contract
Prompt: `I want to tell muesli to type two words into a new document, watch each action and stop the next command part way.`

Needs: network-backend, permission

Desired user-visible outcome: The floating indicator shows the spoken words and ends on **Done**, both fixture words land in TextEdit, the Dictations row carries **Done** and the second run ends when you click the **✕**.

#### Test Execution
> **Feature File:** [MUE-166](computer-use/computer-use-agent.md)
> **Catalog:** [computer-use/computer-use-agent.md](../feature-catalog/computer-use/computer-use-agent.md)

### MUE-167 | Computer use actions

#### Description
A typed word and a Return reach the document while a Command Q request stops on Confirm without quitting TextEdit.

#### Scenario Contract
Prompt: `I want muesli to type a word and start a new line in my document, with a quit request that asks me before it acts.`

Needs: network-backend, permission

Desired user-visible outcome: `Velmoor` appears with the insertion point on the next line and the Command Q run shows **Confirm** without quitting TextEdit.

#### Test Execution
> **Feature File:** [MUE-167](computer-use/computer-use-tools.md)
> **Catalog:** [computer-use/computer-use-tools.md](../feature-catalog/computer-use/computer-use-tools.md)

### MUE-168 | Cursor overlay

#### Description
A run that clicks and types keeps the words and the stop control in the floating indicator while no marker bubble replaces them.

#### Scenario Contract
Prompt: `I want to see where muesli is working, without losing the words I said or the button that stops it.`

Needs: network-backend, permission

Desired user-visible outcome: The floating indicator stays with its **✕** through every action, no marker bubble replaces it and the run ends on **Done**.

#### Test Execution
> **Feature File:** [MUE-168](computer-use/computer-use-cursor.md)
> **Catalog:** [computer-use/computer-use-cursor.md](../feature-catalog/computer-use/computer-use-cursor.md)

### MUE-169 | Questions during a run

#### Description
The question appears for an ambiguous shortcut request, Submit stays disabled while the answer field is empty, Cancel ends the run and an option answer ends it as well.

#### Scenario Contract
Prompt: `I want muesli to ask me which side of the Command key to use before it changes my computer use shortcut.`

Needs: network-backend, permission

Desired user-visible outcome: The panel shows **Your answer**, the option buttons, **Or type your answer**, **Cancel** and a greyed **Submit** and when **Cancel** ends the run on **Cancelled** and an option answer ends it on **Done** with the badge unchanged.

#### Test Execution
> **Feature File:** [MUE-169](computer-use/computer-use-questions.md)
> **Catalog:** [computer-use/computer-use-questions.md](../feature-catalog/computer-use/computer-use-questions.md)

### MUE-170 | Computer use settings

#### Description
The section shows its rows, the timeout keeps a new value after leaving the pane and a command ends on Failed while Enable planner is off.

#### Scenario Contract
Prompt: `I want to look at the computer use settings, shorten the timeout and see what happens when I switch the planner off.`

Needs: network-backend, permission

Desired user-visible outcome: The rows named in step 2 appear with their values, the timeout keeps 30 after leaving the pane and the spoken command ends on **Failed** with TextEdit staying closed.

#### Test Execution
> **Feature File:** [MUE-170](computer-use/computer-use-settings.md)
> **Catalog:** [computer-use/computer-use-settings.md](../feature-catalog/computer-use/computer-use-settings.md)

### MUE-171 | On-device planner

#### Description
The **On-device** backend hides the **Account** row, leaves only Gemma 4 names in **Planner model**, keeps that state after leaving the pane and lets one spoken command finish on this Mac with no ChatGPT sign-in.

#### Scenario Contract
Prompt: `I want my spoken commands to be planned on this Mac instead of through ChatGPT.`

Needs: model-download, permission

Desired user-visible outcome: **Planner backend** stays on **On-device** after the pane is left and reopened, no **Account** row shows, **Planner model** offers Gemma 4 names only and one spoken command ends on **Done** with `lantern` in the document and a trace whose **Final Status** reads done.

#### Test Execution
> **Feature File:** [MUE-171](computer-use/computer-use-local-planner.md)
> **Catalog:** [computer-use/computer-use-local-planner.md](../feature-catalog/computer-use/computer-use-local-planner.md)

### MUE-172 | Quill rewrites selected text

#### Description
A spoken instruction replaces one highlighted fixture sentence with a version that holds `varnished` while the untouched words `Kestrelite` and `glass` survive and a new row with the **Quill** tag records the rewrite.

#### Scenario Contract
Prompt: `I want to select a sentence in my document and tell muesli to swap one word in it.`

Needs: model-download, permission

Desired user-visible outcome: One highlighted sentence is replaced in place by a version that holds `varnished` and still holds `Kestrelite` and `glass` while a new row with the **Quill** tag shows the rewritten sentence.

#### Test Execution
> **Feature File:** [MUE-172](computer-use/quill-rewrite.md)
> **Catalog:** [computer-use/quill-rewrite.md](../feature-catalog/computer-use/quill-rewrite.md)

### MUE-173 | Quill assistant window

#### Description
One spoken question opens the **Quill** panel with the answer, **Copy** turns into **Copied**, **Follow up** starts a second turn that keeps the earlier answer in view and the pen button closes the panel.

#### Scenario Contract
Prompt: `I want to ask my Mac a question out loud and read the answer in a small window on screen.`

Needs: model-download, permission

Desired user-visible outcome: One spoken question opens the **Quill** panel with an answer, **Copy** changes to **Copied**, **Follow up** starts a second turn whose answer holds `lantern` and the pen button closes the panel.

#### Test Execution
> **Feature File:** [MUE-173](computer-use/quill-assistant.md)
> **Catalog:** [computer-use/quill-assistant.md](../feature-catalog/computer-use/quill-assistant.md)

### MUE-174 | Quill instruction preview

#### Description
The spoken instruction appears under the indicator before the result and the rewrite then lands in the highlighted sentence, so the display never blocks or replaces the edit.

#### Scenario Contract
Prompt: `I want to see what muesli heard while it is still working on my spoken request.`

Needs: model-download, permission

Desired user-visible outcome: The spoken instruction appears in the indicator while the request runs and the highlighted sentence is then replaced by the rewrite, with no instruction text left in the document.

#### Test Execution
> **Feature File:** [MUE-174](computer-use/quill-instruction-preview.md)
> **Catalog:** [computer-use/quill-instruction-preview.md](../feature-catalog/computer-use/quill-instruction-preview.md)

### MUE-175 | Browser automation

#### Description
One spoken request lists the Chrome tabs and a second reads the page text while the copied trace holds the tab title and the fixture sentence.

#### Scenario Contract
Prompt: `I want muesli to look at my Chrome tabs and read the page I have open.`

Needs: network-backend, model-download, permission

Desired user-visible outcome: One spoken request makes the app list the Chrome tabs, a second makes it read the page, both show as tool results in the indicator and the copied trace holds the tab title and the fixture sentence.

#### Test Execution
> **Feature File:** [MUE-175](computer-use/computer-use-browser.md)
> **Catalog:** [computer-use/computer-use-browser.md](../feature-catalog/computer-use/computer-use-browser.md)

---

## 20. EXPORT AND HOOKS (`MUE-176..MUE-182`)

### MUE-176 | Export a meeting

#### Description
**Export…** in the action panel writes the notes as a Markdown file and the whole meeting as a PDF and each saved file opens by itself.

#### Scenario Contract
Prompt: `I want to save my meeting notes as a Markdown file and the whole meeting as a PDF that I can send on.`

Needs: recording

Desired user-visible outcome: Each saved file opens by itself, holds the meeting title with a **Date:** line and holds the document you picked in the menu.

#### Test Execution
> **Feature File:** [MUE-176](export-and-hooks/meeting-export.md)
> **Catalog:** [export-and-hooks/meeting-export.md](../feature-catalog/export-and-hooks/meeting-export.md)

### MUE-177 | Automatic Markdown export

#### Description
One completed meeting writes one Markdown file to the chosen folder and a second completion of the same meeting replaces that file.

#### Scenario Contract
Prompt: `I want each finished meeting to land in a folder as a Markdown file and a later recording of the same meeting to update that file instead of adding a second one.`

Needs: recording, model-download, permission

Desired user-visible outcome: The first stop writes one `-notes.md` file to `lantern-exports` and the second stop leaves that same file, updated.

#### Test Execution
> **Feature File:** [MUE-177](export-and-hooks/auto-export.md)
> **Catalog:** [export-and-hooks/auto-export.md](../feature-catalog/export-and-hooks/auto-export.md)

### MUE-178 | Post-meeting hook

#### Description
A completed meeting runs the chosen hook and the payload it receives carries the meeting title and its recording details.

#### Scenario Contract
Prompt: `I want a script of my own to run after each meeting and to receive the meeting details, so I can check what it is given.`

Needs: recording, model-download, permission

Desired user-visible outcome: The pasted payload names the finished meeting with a title and a duration, so the hook ran and received the meeting details.

#### Test Execution
> **Feature File:** [MUE-178](export-and-hooks/meeting-hook.md)
> **Catalog:** [export-and-hooks/meeting-hook.md](../feature-catalog/export-and-hooks/meeting-hook.md)

### MUE-179 | Import from Granola

#### Description
A Granola CSV import adds its document as one meeting in the **Granola** folder and a repeat import of the same file reports the meeting as already there.

#### Scenario Contract
Prompt: `I want to bring one old Granola meeting into muesli from its CSV export and see that a second import of that file does not add it twice.`

Needs: none

Desired user-visible outcome: The first import adds one meeting in the **Granola** folder and the second import reports that the meeting is already there.

#### Test Execution
> **Feature File:** [MUE-179](export-and-hooks/granola-import.md)
> **Catalog:** [export-and-hooks/granola-import.md](../feature-catalog/export-and-hooks/granola-import.md)

### MUE-180 | iCloud sync

#### Description
The app keeps iCloud sync off without an error and offers the setup action only.

#### Scenario Contract
Prompt: `I want to see what muesli says about iCloud sync and whether it can turn it on in this build.`

Needs: none

Desired user-visible outcome: The section offers **Set up sync** with the note **Set up private iCloud text sync.** and no sync time or error appears at any point.

#### Test Execution
> **Feature File:** [MUE-180](export-and-hooks/icloud-sync.md)
> **Catalog:** [export-and-hooks/icloud-sync.md](../feature-catalog/export-and-hooks/icloud-sync.md)

### MUE-181 | Sync with iPhone or iPad

#### Description
The setup window shows the QR code and the three lines, copies the setup link and does not wait for a device.

#### Scenario Contract
Prompt: `I want to open the phone setup window and copy the setup link to see what it offers.`

Needs: none

Desired user-visible outcome: The window shows the QR code and the three lines, the button copies the setup link and no waiting line appears at any point.

#### Test Execution
> **Feature File:** [MUE-181](export-and-hooks/iphone-bridge.md)
> **Catalog:** [export-and-hooks/iphone-bridge.md](../feature-catalog/export-and-hooks/iphone-bridge.md)

### MUE-182 | Record origin badge

#### Description
The imported meeting shows **Imported from Granola** in the list and in its header and the local recording shows **Mac** in the Timeline.

#### Scenario Contract
Prompt: `I want to see where each meeting came from, both the one I imported from Granola and the one I recorded here.`

Needs: recording

Desired user-visible outcome: The imported meeting shows **Imported from Granola** in the list and in its header and the local recording shows **Mac** in the Timeline.

#### Test Execution
> **Feature File:** [MUE-182](export-and-hooks/sync-origin.md)
> **Catalog:** [export-and-hooks/sync-origin.md](../feature-catalog/export-and-hooks/sync-origin.md)

---

## 21. COMMAND LINE (`MUE-183..MUE-203`, `MUE-242..MUE-262`, `MUE-264`)

### MUE-183 | Show the command spec

#### Description
The printed JSON lists every command and carries a `meetings search` entry with its usage line, summary and example.

#### Scenario Contract
Prompt: `I want to see the whole command list and what each command is for before I run one.`

Needs: none

Desired user-visible outcome: The JSON lists more than ten commands and its `meetings search` entry carries a usage line with `--from` and `--until`, the read-only summary and an example.

#### Test Execution
> **Feature File:** [MUE-183](command-line/spec.md)
> **Catalog:** [command-line/spec.md](../feature-catalog/command-line/spec.md)

### MUE-184 | Show resolved paths

#### Description
The default call reports an existing database, and a call with `--support-dir` points at the chosen empty folder and reports no database there.

#### Scenario Contract
Prompt: `I want to know which library the command line will use before I read anything from it.`

Needs: none

Desired user-visible outcome: The default call reports `databaseExists` as `true` and the override call reports it as `false` for the chosen empty folder. The two `supportDirectory` values must also differ.

#### Test Execution
> **Feature File:** [MUE-184](command-line/info.md)
> **Catalog:** [command-line/info.md](../feature-catalog/command-line/info.md)

### MUE-185 | Read model terms

#### Description
The read call prints the terms and the policy and ends with the accept hint, and a model name other than medasr is refused.

#### Scenario Contract
Prompt: `I want to read the MedASR terms in my terminal before I decide whether to use that model.`

Needs: none

Desired user-visible outcome: The terms and the policy print in full and the last line gives the accept command. Another model name must also be refused.

#### Test Execution
> **Feature File:** [MUE-185](command-line/model-terms.md)
> **Catalog:** [command-line/model-terms.md](../feature-catalog/command-line/model-terms.md)

### MUE-186 | Transcribe an audio file

#### Description
The default call prints the transcript, while the JSON call reports the model and a saved meeting id and the Markdown call writes a file with the transcript.

#### Scenario Contract
Prompt: `I want to turn a recording I already made into text without opening the app.`

Needs: recording, model-download

Desired user-visible outcome: The plain text call prints the fixture speech and the JSON call reports the `parakeet-unified` model and a saved meeting id. The meeting must appear in **Meetings** with speech in its **Transcript** view and the `meetings list` output must name `CLI Audio Import` for it. The Markdown file must hold the transcript.

#### Test Execution
> **Feature File:** [MUE-186](command-line/transcribe.md)
> **Catalog:** [command-line/transcribe.md](../feature-catalog/command-line/transcribe.md)

### MUE-187 | List meetings

#### Description
The list shows the fixture meeting first with a numeric id and a word count above zero, while `--limit 1` returns only that row and `--limit 0` is refused.

#### Scenario Contract
Prompt: `I want to find the number of my latest meeting so I can read its details.`

Needs: recording

Desired user-visible outcome: The fixture meeting is the first row with a whole-number id and a word count above zero. The `--limit 1` call must return exactly one row and the `--limit 0` call must be refused.

#### Test Execution
> **Feature File:** [MUE-187](command-line/meetings-list.md)
> **Catalog:** [command-line/meetings-list.md](../feature-catalog/command-line/meetings-list.md)

### MUE-188 | Get a meeting

#### Description
The detail payload matches the newest meeting and holds a transcript with the fixture words, while an unknown id returns a not-found error that points at the list command.

#### Scenario Contract
Prompt: `I want to read the full transcript of my latest meeting from the terminal.`

Needs: recording

Desired user-visible outcome: The detail payload carries the newest meeting title, a transcript that includes `lantern` and a word count above zero. The unknown id must return a not-found error whose fix names the list command.

#### Test Execution
> **Feature File:** [MUE-188](command-line/meetings-get.md)
> **Catalog:** [command-line/meetings-get.md](../feature-catalog/command-line/meetings-get.md)

### MUE-189 | Search meetings

#### Description
A word search returns the fixture meeting with an excerpt, while a three-word search returns the same meeting although the words are apart and a limit of zero is refused.

#### Scenario Contract
Prompt: `I want to find the meeting where we talked about the budget.`

Needs: recording

Desired user-visible outcome: The app search and both command searches return the fixture meeting with an excerpt. A limit of zero must also be refused.

#### Test Execution
> **Feature File:** [MUE-189](command-line/meetings-search.md)
> **Catalog:** [command-line/meetings-search.md](../feature-catalog/command-line/meetings-search.md)

### MUE-190 | Update meeting notes

#### Description
The notes body passed on the command line shows in the app and in the command output, while the transcript and the manual notes stay as they were.

#### Scenario Contract
Prompt: `I want to replace the notes of one meeting from a text file and then see the new notes in the app.`

Needs: recording

Desired user-visible outcome: The command reports success with the new body in `formattedNotes`, the same body shows under **Notes**, and the transcript and the manual notes are unchanged.

#### Test Execution
> **Feature File:** [MUE-190](command-line/meetings-update-notes.md)
> **Catalog:** [command-line/meetings-update-notes.md](../feature-catalog/command-line/meetings-update-notes.md)

### MUE-191 | List dictations

#### Description
A dictation made for this run is the first row, with its time, length, word count and app context, and no transcript text.

#### Scenario Contract
Prompt: `I want to see my recent dictations as rows with their basic details and no transcript text.`

Needs: recording, permission

Desired user-visible outcome: The first row carries `id`, `timestamp`, `durationSeconds`, `wordCount` and `appContext`, matches the dictation you just made, and no row carries the transcript text.

#### Test Execution
> **Feature File:** [MUE-191](command-line/dictations-list.md)
> **Catalog:** [command-line/dictations-list.md](../feature-catalog/command-line/dictations-list.md)

### MUE-192 | Get a dictation

#### Description
The newest dictation comes back with its stored text and its list fields, and an unknown id returns a not-found error.

#### Scenario Contract
Prompt: `I want to read the full text of one of my dictations by its id.`

Needs: recording, permission

Desired user-visible outcome: The record carries `rawText` with the words you spoke, the same `id`, `timestamp`, `wordCount` and `appContext` as the list row, and the unknown id fails with `not_found`.

#### Test Execution
> **Feature File:** [MUE-192](command-line/dictations-get.md)
> **Catalog:** [command-line/dictations-get.md](../feature-catalog/command-line/dictations-get.md)

### MUE-193 | Search screen history

#### Description
A capture of a window holding the word lantern comes back as the first JSON row and also shows in the app search.

#### Scenario Contract
Prompt: `I want to find the moment a word was on my screen by searching the captured text.`

Needs: permission

Desired user-visible outcome: The first row describes the capture you just made, its `ocrText` holds the search word, and the app search lists the same capture first.

#### Test Execution
> **Feature File:** [MUE-193](command-line/time-turner-search.md)
> **Catalog:** [command-line/time-turner-search.md](../feature-catalog/command-line/time-turner-search.md)

### MUE-194 | Get a screen capture

#### Description
One capture returns its text without an export, then with an output path writes a PNG and refuses a second write to the same file.

#### Scenario Contract
Prompt: `I want to read one screen capture and save its picture as a file I can look at.`

Needs: permission

Desired user-visible outcome: The capture text comes back, the call with an output path writes the PNG and reports its path, the picture matches the capture, and the repeated export is refused.

#### Test Execution
> **Feature File:** [MUE-194](command-line/time-turner-get.md)
> **Catalog:** [command-line/time-turner-get.md](../feature-catalog/command-line/time-turner-get.md)

### MUE-195 | Read screen history

#### Description
The last fifteen minutes come back with observations in ascending time order inside the reported range and with a paging field.

#### Scenario Contract
Prompt: `I want to read what was on my screen in the last minutes in the order it happened.`

Needs: permission

Desired user-visible outcome: The observations come back oldest first inside the range reported in `from` and `until`, and `--limit 2` returns two rows with `hasMore` true while more remain.

#### Test Execution
> **Feature File:** [MUE-195](command-line/time-turner-history.md)
> **Catalog:** [command-line/time-turner-history.md](../feature-catalog/command-line/time-turner-history.md)

### MUE-196 | List Vidshot captures

#### Description
A capture made for this run is the first row, with its state, length, title and bundle path.

#### Scenario Contract
Prompt: `I want to see my recent Vidshot recordings listed with their state and title.`

Needs: permission

Desired user-visible outcome: The first row describes the capture you just made, its `state` reads `ready`, and its `title` matches the title on the **Vidshots** page.

#### Test Execution
> **Feature File:** [MUE-196](command-line/captures-list.md)
> **Catalog:** [command-line/captures-list.md](../feature-catalog/command-line/captures-list.md)

### MUE-197 | Get a Vidshot capture

#### Description
One saved capture is read twice, once without the manifest and once with it. Both payloads carry the saved summary and the available paths.

#### Scenario Contract
Prompt: `I want to read back the summary and the saved file paths of one Vidshot capture from the command line.`

Needs: recording, permission

Desired user-visible outcome: Both runs exit with status 0, the first JSON carries a `summary` and a `paths` object with a `summary` path and no top-level `manifest` object and the second JSON adds that object.

#### Test Execution
> **Feature File:** [MUE-197](command-line/captures-get.md)
> **Catalog:** [command-line/captures-get.md](../feature-catalog/command-line/captures-get.md)

### MUE-198 | Read capture frames

#### Description
The frame list of a finished capture carries timestamps and absolute paths that match the frame paths of the same capture in the capture payload.

#### Scenario Contract
Prompt: `I want to list the saved screenshots of one Vidshot capture so I can pick one and open it.`

Needs: recording, permission

Desired user-visible outcome: The `frames` list is not empty, every listed file path ends in `.png` and each of those paths appears in the `paths.frames` list of the capture payload.

#### Test Execution
> **Feature File:** [MUE-198](command-line/captures-frames.md)
> **Catalog:** [command-line/captures-frames.md](../feature-catalog/command-line/captures-frames.md)

### MUE-199 | Render a capture span

#### Description
Both selectors render frames with a span and a contact sheet. A call with no selector is refused before anything renders.

#### Scenario Contract
Prompt: `I want to pull a few seconds out of a Vidshot capture as images, once around a time I choose and once around a mark I made.`

Needs: recording, permission

Desired user-visible outcome: Both selector runs exit with status 0 and each prints a contact sheet path and at least one frame. The call with no selector is refused.

#### Test Execution
> **Feature File:** [MUE-199](command-line/captures-zoom.md)
> **Catalog:** [command-line/captures-zoom.md](../feature-catalog/command-line/captures-zoom.md)

### MUE-200 | Sample history

#### Description
A dictation falls inside the sampled interval and is returned when its source is selected, while an unknown source and a timestamp without a zone are refused.

#### Scenario Contract
Prompt: `I want to pull a bounded sample of my own saved history for a time range and see which source names the command accepts.`

Needs: recording, model-download, permission

Desired user-visible outcome: The interval returns the dictated sentence when the dictations source is selected. Both a bad source name and a timestamp without a zone are refused.

#### Test Execution
> **Feature File:** [MUE-200](command-line/history-sample.md)
> **Catalog:** [command-line/history-sample.md](../feature-catalog/command-line/history-sample.md)

### MUE-201 | Read a history record

#### Description
A dictation record is read with its text and its revision while the same command refuses a meeting source.

#### Scenario Contract
Prompt: `I want to read back one of my dictations and check that the command will not hand me a meeting that way.`

Needs: recording, model-download, permission

Desired user-visible outcome: The dictation read returns its text with a revision and the meeting read is refused with status 4.

#### Test Execution
> **Feature File:** [MUE-201](command-line/history-read.md)
> **Catalog:** [command-line/history-read.md](../feature-catalog/command-line/history-read.md)

### MUE-202 | List skills

#### Description
The list holds the five built-in task ids, a row for the automatic template and a row for the template created in this run.

#### Scenario Contract
Prompt: `I want to see which history tasks and meeting templates I can read, including one I just added in the app.`

Needs: none

Desired user-visible outcome: Every built-in task id is listed with its `requiresQuery` value and the template created in the app appears with an id that begins with `template-`.

#### Test Execution
> **Feature File:** [MUE-202](command-line/skills-list.md)
> **Catalog:** [command-line/skills-list.md](../feature-catalog/command-line/skills-list.md)

### MUE-203 | Get a skill

#### Description
A built-in task and a template both return instructions, the Markdown flag prints plain Markdown and an unknown id is refused as not found.

#### Scenario Contract
Prompt: `I want to read the instructions of one history task and one template and get a Markdown copy I could hand to another tool.`

Needs: none

Desired user-visible outcome: Each known id returns non-empty instructions and the Markdown run prints front matter with the skill name and the unknown id is refused with status 3.

#### Test Execution
> **Feature File:** [MUE-203](command-line/skills-get.md)
> **Catalog:** [command-line/skills-get.md](../feature-catalog/command-line/skills-get.md)

### MUE-242 | List people for speaker naming

#### Description
The people of the scratch library come back with their id and sample count, a query narrows them and a bad limit is refused.

#### Scenario Contract
Prompt: `I want to see which people I can put on a speaker, with the id the command line needs.`

Needs: model-download

Desired user-visible outcome: The two fixture people are listed with an id and a sample count, the query keeps one of them and the limit 0 is refused.

#### Test Execution
> **Feature File:** [MUE-242](command-line/speakers-people.md)
> **Catalog:** [command-line/speakers-people.md](../feature-catalog/command-line/speakers-people.md)

### MUE-243 | Show the speakers of a meeting

#### Description
The speaker labels of the fixture meeting come back with their line counts and an unknown meeting is refused.

#### Scenario Contract
Prompt: `I want to see who speaks in one meeting and which speakers still have no name.`

Needs: model-download

Desired user-visible outcome: The fixture meeting lists **Speaker 1** and **Speaker 2** with line counts and no name, the unknown meeting fails with `not_found`, and a missing library and a call without a meeting ID each print a failure envelope with their own exit status.

#### Test Execution
> **Feature File:** [MUE-243](command-line/speakers-show.md)
> **Catalog:** [command-line/speakers-show.md](../feature-catalog/command-line/speakers-show.md)

### MUE-244 | Name a speaker label

#### Description
A dry run predicts the name, the write names the label in the open lane app, the printed undo clears it, and --create adds a new person whose printed undo clears the label and keeps the person while something else uses them, and removes them once nothing does.

#### Scenario Contract
Prompt: `I want to name the first speaker of a meeting from the command line and see the name in the app at once.`

Needs: model-download

Desired user-visible outcome: The dry run predicts `Captain Teasel` and writes nothing, the write names **Speaker 1** in the open lane app, a second assign is refused, the printed undo clears the name and an unknown address is refused without being printed back. Then `--create` makes `Ada Synthetic` only in the real run, a second `--create` reuses that person, the printed undo clears **Speaker 1** but keeps the person with a warning while **Speaker 2** still uses them, and removes the person once nothing does. Then `--create` with that deleted id is not found, and an address with `--create` is refused without being printed back.

#### Test Execution
> **Feature File:** [MUE-244](command-line/speakers-assign.md)
> **Catalog:** [command-line/speakers-assign.md](../feature-catalog/command-line/speakers-assign.md)

### MUE-245 | Rename a speaker label

#### Description
A named label moves to the other fixture person, an unnamed label is refused, the printed undo restores the first person, a --create dry run makes no person and --create with --remove-person is refused.

#### Scenario Contract
Prompt: `I named the wrong person on a speaker and want to change it to the right one from the command line.`

Needs: model-download

Desired user-visible outcome: The dry run predicts `Doctor Bramble` and writes nothing, the write moves **Speaker 1** to `Doctor Bramble`, an unnamed label is refused and the undo restores `Captain Teasel`. A `--create` dry run predicts `Ada Synthetic` without making the person, and `--create` with `--remove-person` is refused.

#### Test Execution
> **Feature File:** [MUE-245](command-line/speakers-rename.md)
> **Catalog:** [command-line/speakers-rename.md](../feature-catalog/command-line/speakers-rename.md)

### MUE-246 | Clear a speaker name

#### Description
The name of a label goes, its voice sample stops teaching, a second clear changes nothing, the printed undo names it again and a --remove-person dry run predicts the removal while a wrong id is refused.

#### Scenario Contract
Prompt: `I want to take a speaker name back from the command line.`

Needs: model-download

Desired user-visible outcome: The dry run predicts an empty label and writes nothing, the clear leaves **Speaker 1** without a name and an unconfirmed sample, a second clear changes nothing and the undo names it again. A `--remove-person` dry run predicts removing `Captain Teasel` with a warning and keeps the person, and a `--remove-person` id that is not the label's person is refused.

#### Test Execution
> **Feature File:** [MUE-246](command-line/speakers-clear.md)
> **Catalog:** [command-line/speakers-clear.md](../feature-catalog/command-line/speakers-clear.md)

### MUE-247 | Accept a speaker suggestion

#### Description
The waiting suggestion on one label becomes a locked user name and a second accept changes nothing.

#### Scenario Contract
Prompt: `I want to accept the name muesli suggests for one speaker from the command line.`

Needs: model-download

Desired user-visible outcome: The dry run predicts `Captain Teasel` and writes nothing, an accept on another route is refused, the accept makes a locked user name of the suggestion and prints no undo, and a second accept changes nothing.

#### Test Execution
> **Feature File:** [MUE-247](command-line/speakers-accept.md)
> **Catalog:** [command-line/speakers-accept.md](../feature-catalog/command-line/speakers-accept.md)

### MUE-248 | Reject a speaker suggestion

#### Description
The waiting suggestion on one label goes and stays rejected, and an assign to the same person names the label and clears the rejection.

#### Scenario Contract
Prompt: `I want to tell muesli that a suggested speaker is not that person, from the command line.`

Needs: model-download

Desired user-visible outcome: The dry run changes nothing, the reject removes the suggestion, lists `Captain Teasel` as rejected and prints no undo, and an assign to the same person names the label and clears the rejection.

#### Test Execution
> **Feature File:** [MUE-248](command-line/speakers-reject.md)
> **Catalog:** [command-line/speakers-reject.md](../feature-catalog/command-line/speakers-reject.md)

### MUE-249 | Run the older meetings speaker review

#### Description
The dry run counts one older meeting, the run stores one suggestion and names nothing, with one progress line on stderr.

#### Scenario Contract
Prompt: `I want muesli to check my older meetings for speakers it already knows, from the command line, without naming anyone yet.`

Needs: recording, model-download

Desired user-visible outcome: The dry run counts one meeting and its audio and writes nothing, the run reviews that meeting with one progress line and stores one suggestion of `Captain Teasel`, no label is named, the printed undo removes the batch and a `--limit` of 0 is refused.

#### Test Execution
> **Feature File:** [MUE-249](command-line/speakers-review-run.md)
> **Catalog:** [command-line/speakers-review-run.md](../feature-catalog/command-line/speakers-review-run.md)

### MUE-250 | List speaker review batches

#### Description
The batch of a command line review is listed first with its meeting and counts.

#### Scenario Contract
Prompt: `I want to see the speaker reviews that ran on my older meetings and their ids.`

Needs: recording, model-download

Desired user-visible outcome: The batch is listed first with one meeting, voice prints above 0, one suggested row and no applied row.

#### Test Execution
> **Feature File:** [MUE-250](command-line/speakers-review-list.md)
> **Catalog:** [command-line/speakers-review-list.md](../feature-catalog/command-line/speakers-review-list.md)

### MUE-251 | Show a speaker review batch

#### Description
The suggestion of the batch is listed with its meeting, label, person and confidence, and an unknown batch is refused.

#### Scenario Contract
Prompt: `I want to see what one speaker review suggested before I decide on it.`

Needs: recording, model-download

Desired user-visible outcome: The batch lists one suggested row of `Captain Teasel` with a confidence word, and an unknown id fails with `not_found`.

#### Test Execution
> **Feature File:** [MUE-251](command-line/speakers-review-show.md)
> **Catalog:** [command-line/speakers-review-show.md](../feature-catalog/command-line/speakers-review-show.md)

### MUE-252 | Accept a speaker review batch

#### Description
A dry run names what it would accept, the accept names the label and keeps the batch id, and the review undo takes the name back.

#### Scenario Contract
Prompt: `I want to accept everything one speaker review suggested.`

Needs: recording, model-download

Desired user-visible outcome: The dry run reports one item it would accept and writes nothing, the accept names the label `Captain Teasel` and the batch then counts one applied row, and the review undo removes that name.

#### Test Execution
> **Feature File:** [MUE-252](command-line/speakers-review-accept.md)
> **Catalog:** [command-line/speakers-review-accept.md](../feature-catalog/command-line/speakers-review-accept.md)

### MUE-253 | Reject a speaker review batch

#### Description
A dry run names what it would reject, the reject records the rejection and the review undo removes it.

#### Scenario Contract
Prompt: `I want to say no to everything one speaker review suggested.`

Needs: recording, model-download

Desired user-visible outcome: The dry run reports one item it would reject and writes nothing, the reject lists `Captain Teasel` as rejected on the label, and the review undo removes that rejection.

#### Test Execution
> **Feature File:** [MUE-253](command-line/speakers-review-reject.md)
> **Catalog:** [command-line/speakers-review-reject.md](../feature-catalog/command-line/speakers-review-reject.md)

### MUE-254 | Undo a speaker review batch

#### Description
The dry run lists what the undo removes, the undo removes the batch with its rows and the meeting is offered to the next review again.

#### Scenario Contract
Prompt: `I want to take back one speaker review completely.`

Needs: recording, model-download

Desired user-visible outcome: The dry run lists the rows it would remove and writes nothing, the undo removes the batch, the list no longer shows it and the next review counts the meeting again.

#### Test Execution
> **Feature File:** [MUE-254](command-line/speakers-review-undo.md)
> **Catalog:** [command-line/speakers-review-undo.md](../feature-catalog/command-line/speakers-review-undo.md)

### MUE-255 | List dictionary words

#### Description
Three invented words of a lane dictionary come back in the Dictionary screen's order with its counts, each filter narrows them, a loosely typed tag still names its tag, and a bad limit, a missing folder, a blank tag and an unknown flag are refused.

#### Scenario Contract
Prompt: `I want to see the words in my muesli dictionary from the command line, filtered and sorted the way the Dictionary screen does it.`

Needs: none

Desired user-visible outcome: The three invented words come back with the tag filter in the screen's order and count label, each other filter and sort gives the screen's rows, an unknown tag is dropped with a warning, a tag typed with other case and spaces still names its tag, and the bad limit, the missing folder, the blank tag and the unknown flag are refused with their own exit status.

#### Test Execution
> **Feature File:** [MUE-255](command-line/dictionary-list.md)
> **Catalog:** [command-line/dictionary-list.md](../feature-catalog/command-line/dictionary-list.md)

### MUE-256 | Show a dictionary word

#### Description
One invented word of a lane dictionary comes back by its id or by its text with case and runs of spaces ignored, an unknown word is refused with a fix that names both list commands, and an unreadable dictionary refuses a word it cannot show.

#### Scenario Contract
Prompt: `I want to look up one word in my muesli dictionary from the command line and see its replacement, threshold and tags.`

Needs: none

Desired user-visible outcome: `Caivex` comes back by its id and by `  CAIVEX `, `Zentrabox Arch` comes back by `zentrabox   arch`, `Quillmere` fails with `not_found` and a fix that names both list commands, and a temporary folder whose dictionary cannot be read refuses `Caivex` with `invalid_input` and still shows `muesli`.

#### Test Execution
> **Feature File:** [MUE-256](command-line/dictionary-show.md)
> **Catalog:** [command-line/dictionary-show.md](../feature-catalog/command-line/dictionary-show.md)

### MUE-257 | Add dictionary words

#### Description
A dry run predicts two new words, the write adds them with a dated backup and the open lane app shows them without a reload, four bad adds are refused with status 4, the words survive a save of another setting, and a temporary folder with no dictionary shows how an add over the built-in default is named and stored.

#### Scenario Contract
Prompt: `I want to add words to my muesli dictionary from the command line, even while muesli is open, without losing my other settings.`

Needs: none

Desired user-visible outcome: The dry run predicts `Caivex` and `Plinthwick` and writes nothing, the write adds them with `verified` set to `true` and a dated backup, the open lane app shows them without a reload, four bad adds are refused with status 4, `Caivex` is still found after the lane app saved another setting, and in a temporary folder with no dictionary the add of the default word names `muesli` in its fix and a write stores the list.

#### Test Execution
> **Feature File:** [MUE-257](command-line/dictionary-add.md)
> **Catalog:** [command-line/dictionary-add.md](../feature-catalog/command-line/dictionary-add.md)

### MUE-258 | Edit dictionary words

#### Description
A dry run predicts a new threshold and tag, the write keeps the word's id with a dated backup, an edit that changes nothing writes nothing, eight bad edits are refused, a loosely typed tag is removed and a rename keeps the id.

#### Scenario Contract
Prompt: `I want to change the threshold, tags and spelling of a word in my muesli dictionary from the command line.`

Needs: none

Desired user-visible outcome: The dry run predicts `Caivex` at 90 percent with the tag `orchard` and writes nothing, the write keeps its id with `verified` set to `true` and a dated backup, the open lane app shows the new tag, a repeated edit writes nothing, eight bad edits are refused, one word named by text and by id renames, a tag typed with other case and spaces is removed and a rename keeps the id.

#### Test Execution
> **Feature File:** [MUE-258](command-line/dictionary-edit.md)
> **Catalog:** [command-line/dictionary-edit.md](../feature-catalog/command-line/dictionary-edit.md)

### MUE-259 | Remove dictionary words

#### Description
A dry run predicts the removal, the write removes two words by id and by text with a dated backup and the open lane app drops them, an unknown word is refused and an add brings them back.

#### Scenario Contract
Prompt: `I want to remove words from my muesli dictionary from the command line and know I can get them back.`

Needs: none

Desired user-visible outcome: The dry run predicts the removal of `Zentrabox` and `Plinthwick` and writes nothing, the write leaves `Caivex` alone with `verified` set to `true` and a dated backup, the open lane app drops both rows, the unknown word fails with `not_found` and exit status 3, a call without a word fails with `invalid_input` and exit status 4, and an add brings both words back.

#### Test Execution
> **Feature File:** [MUE-259](command-line/dictionary-remove.md)
> **Catalog:** [command-line/dictionary-remove.md](../feature-catalog/command-line/dictionary-remove.md)

### MUE-260 | Import a dictionary file

#### Description
A file exported from the lane imports back with one added, one updated and the rest skipped, the dry run writes nothing, the write makes a dated backup, and a missing or bad file is refused.

#### Scenario Contract
Prompt: `I want to import a list of words into my muesli dictionary from the command line and see what it adds and changes first.`

Needs: none

Desired user-visible outcome: The exported file imports back with one added, one updated and every other word skipped, the dry run writes nothing, the write merges them with `verified` set to `true` and a dated backup, a second import changes nothing, and the missing and bad files are refused.

#### Test Execution
> **Feature File:** [MUE-260](command-line/dictionary-import.md)
> **Catalog:** [command-line/dictionary-import.md](../feature-catalog/command-line/dictionary-import.md)

### MUE-261 | Export the dictionary

#### Description
The lane's words come back as the Dictionary screen's portable list, a new file is written only without the dry run, an existing file is never replaced, the dry run refuses each output the real run refuses, an unreadable dictionary writes no file and the dictionary stays as it was.

#### Scenario Contract
Prompt: `I want to export my muesli dictionary to a file from the command line without changing anything in muesli.`

Needs: none

Desired user-visible outcome: The export returns the lane's words as portable entries without ids, the dry run names the new file without writing it, the write makes it, a second write to the same file is refused, the exported file imports back as all skipped, the dictionary keeps its words, the dry run refuses a missing or locked folder, a folder, a dangling link, a long name and a path ending in a slash as the real run does, and an unreadable dictionary refuses a file but returns the default word flagged.

#### Test Execution
> **Feature File:** [MUE-261](command-line/dictionary-export.md)
> **Catalog:** [command-line/dictionary-export.md](../feature-catalog/command-line/dictionary-export.md)

### MUE-262 | Try the dictionary on a text

#### Description
Each replacement of a typed text and of the lane's fixture meeting comes back with its line, the words heard, the entry and whether it changes the text, a piped text with Windows line breaks keeps its lines, bad input is refused with its own exit status, and nothing is saved.

#### Scenario Contract
Prompt: `I want to see what my muesli dictionary would change in a piece of text before I rely on it in a meeting.`

Needs: model-download

Desired user-visible outcome: The typed text turns `zentrabax` into `Zentrabox` as a fuzzy match, the changed-only list drops the exact match, two sources are refused, the fixture meeting shows `budget` turned into `Caivex` with its timestamps and speaker labels kept, a piped text with a byte order mark and Windows line breaks keeps its two lines and labels, bytes that are not UTF-8 and a file that is not a library are refused with status 4 and 6, and the meeting in the lane app still reads `budget`.

#### Test Execution
> **Feature File:** [MUE-262](command-line/dictionary-apply.md)
> **Catalog:** [command-line/dictionary-apply.md](../feature-catalog/command-line/dictionary-apply.md)

### MUE-264 | Remove an unused person

#### Description
On a copy of the library, a dry run predicts removing an unused person and writes nothing, a person in a meeting's people is refused with the kind and the meeting, and the real run removes the unused person.

#### Scenario Contract
Prompt: `I want to delete a person that is left over in my library from the command line.`

Needs: model-download

Desired user-visible outcome: The dry run predicts removing `Ada Synthetic` with one typed-name identifier and leaves the copy byte for byte, `Captain Teasel` is refused with `meetingPeople` and the meeting id and nothing is written, and the real run removes `Ada Synthetic`, after which the name finds nobody.

#### Test Execution
> **Feature File:** [MUE-264](command-line/speakers-remove-person.md)
> **Catalog:** [command-line/speakers-remove-person.md](../feature-catalog/command-line/speakers-remove-person.md)

---

## 22. APP SHELL (`MUE-204..MUE-229`, `MUE-263`)

### MUE-204 | Menu bar menu

#### Description
The menu bar menu lists the recording, dictation and model rows and its Settings item opens the Settings screen.

#### Scenario Contract
Prompt: `I want to see what the menu bar icon offers and open the muesli settings from it.`

Needs: none

Desired user-visible outcome: The menu lists the recording row and the three submenus, each submenu opens and the Settings item opens the Settings screen.

#### Test Execution
> **Feature File:** [MUE-204](app-shell/menu-bar-menu.md)
> **Catalog:** [app-shell/menu-bar-menu.md](../feature-catalog/app-shell/menu-bar-menu.md)

### MUE-205 | Menu bar icon

#### Description
The tile chosen under **Menu bar icon** becomes the menu bar mark and the earlier tile restores the old mark.

#### Scenario Contract
Prompt: `I want to change the little symbol muesli shows in the menu bar and then put it back.`

Needs: none

Desired user-visible outcome: The menu bar symbol changes to the microphone and back while the outline follows the tile that was clicked.

#### Test Execution
> **Feature File:** [MUE-205](app-shell/menu-bar-icon.md)
> **Catalog:** [app-shell/menu-bar-icon.md](../feature-catalog/app-shell/menu-bar-icon.md)

### MUE-206 | Dashboard window

#### Description
The dashboard window opens in front, closes and reopens on the same screen, resizes down to a stop and opens search on Command-F.

#### Scenario Contract
Prompt: `I want to open the muesli window, close it, open it again and make it smaller.`

Needs: none

Desired user-visible outcome: The window opens in front, closes without quitting the app, reopens on the same screen, stops at its minimum size and Command-F opens the search panel.

#### Test Execution
> **Feature File:** [MUE-206](app-shell/dashboard-window.md)
> **Catalog:** [app-shell/dashboard-window.md](../feature-catalog/app-shell/dashboard-window.md)

### MUE-207 | Sidebar navigation

#### Description
The sidebar rows open their screens, the Meetings tree folds and unfolds and the toggle collapses the sidebar to a rail and restores it.

#### Scenario Contract
Prompt: `I want to move between the muesli screens from the sidebar and fold the sidebar away when I need the space.`

Needs: none

Desired user-visible outcome: Each row opens its screen, the tree folds and unfolds and the rail keeps the icons and returns the full sidebar.

#### Test Execution
> **Feature File:** [MUE-207](app-shell/sidebar.md)
> **Catalog:** [app-shell/sidebar.md](../feature-catalog/app-shell/sidebar.md)

### MUE-208 | Reorder sidebar items

#### Description
Moving **Dictations** up with the row menu puts it above **Time Turner** and the new order survives a quit and a relaunch.

#### Scenario Contract
Prompt: `I want to put the Dictations row higher in the sidebar and have it stay there after I restart muesli.`

Needs: none

Desired user-visible outcome: **Dictations** moves above **Time Turner** and holds that place after the relaunch.

#### Test Execution
> **Feature File:** [MUE-208](app-shell/sidebar-order.md)
> **Catalog:** [app-shell/sidebar-order.md](../feature-catalog/app-shell/sidebar-order.md)

### MUE-209 | Settings window and panes

#### Description
The Settings item opens the Settings screen in the dashboard window, the picker switches panes in place and the pane chosen last comes back.

#### Scenario Contract
Prompt: `I want to open the muesli settings and move between the panes without opening new windows.`

Needs: none

Desired user-visible outcome: Each pane name swaps the rows in place and the Settings screen comes back on the pane chosen last.

#### Test Execution
> **Feature File:** [MUE-209](app-shell/settings-window.md)
> **Catalog:** [app-shell/settings-window.md](../feature-catalog/app-shell/settings-window.md)

### MUE-210 | Launch at login

#### Description
Turning **Launch at login** on adds muesli to the login items and turning it off removes it.

#### Scenario Contract
Prompt: `I want muesli to start by itself when I log in to my Mac and to be able to turn that off again.`

Needs: none

Desired user-visible outcome: The switch stays on, muesli appears in the login items and the switch turns off again when it is clicked.

#### Test Execution
> **Feature File:** [MUE-210](app-shell/launch-at-login.md)
> **Catalog:** [app-shell/launch-at-login.md](../feature-catalog/app-shell/launch-at-login.md)

### MUE-211 | Application menus

#### Description
The **View** and **Edit** commands select the named dashboard pages and present the search field, and the meeting commands stay greyed while no meeting records.

#### Scenario Contract
Prompt: `I want to move between the main pages from the menu bar and find the search field there.`

Needs: none

Desired user-visible outcome: **Dictations** and **Meetings** select those sidebar pages, Command-6 selects **People**, Command-F shows the search field, and both meeting commands stay greyed while no meeting records.

#### Test Execution
> **Feature File:** [MUE-211](app-shell/app-menus.md)
> **Catalog:** [app-shell/app-menus.md](../feature-catalog/app-shell/app-menus.md)

### MUE-212 | Onboarding

#### Description
Setup counts five steps for a meetings user, offers **Continue** for a model already on disk, and ends on the **Timeline** page of the dashboard.

#### Scenario Contract
Prompt: `I am starting muesli for the first time and want setup for meeting notes without granting every permission now.`

Needs: model-download

Desired user-visible outcome: The **Meetings** choice gives five dots, the model step offers **Continue**, and **Set up later** ends setup with the dashboard on **Timeline**.

#### Test Execution
> **Feature File:** [MUE-212](app-shell/onboarding.md)
> **Catalog:** [app-shell/onboarding.md](../feature-catalog/app-shell/onboarding.md)

### MUE-213 | Onboarding permission gate

#### Description
Grant the microphone permission inside setup and check that the gate keeps the primary button disabled while the other permissions are still missing.

#### Scenario Contract
Prompt: `I want to see how muesli asks for microphone access before it lets me continue setup.`

Needs: model-download, permission

Desired user-visible outcome: The step shows one title and a counter per permission, the primary button stays disabled while access is missing, and **Set up later** ends setup with the dashboard open.

#### Test Execution
> **Feature File:** [MUE-213](app-shell/onboarding-permissions.md)
> **Catalog:** [app-shell/onboarding-permissions.md](../feature-catalog/app-shell/onboarding-permissions.md)

### MUE-214 | Permissions settings

#### Description
Each permission row reports its state, the arrow beside a row opens that permission pane in System Settings and the restart row offers a choice.

#### Scenario Contract
Prompt: `I want to check which permissions muesli has and open the right System Settings pane for one that is missing.`

Needs: permission

Desired user-visible outcome: Every listed permission shows **Granted** or a **Grant** button, the arrow opens the pane for its own permission, and the last row offers a restart that **Later** can cancel.

#### Test Execution
> **Feature File:** [MUE-214](app-shell/permissions.md)
> **Catalog:** [app-shell/permissions.md](../feature-catalog/app-shell/permissions.md)

### MUE-215 | Permission drag guide

#### Description
The guide appears over System Settings with a draggable app row, and after a drop inside the permission list it shows the turn-on message with **If it appears above, turn on its switch**.

#### Scenario Contract
Prompt: `I want to add muesli to the accessibility list by dragging the row the app shows me.`

Needs: model-download, permission

Desired user-visible outcome: The guide appears over System Settings with the drag instruction and the app row, and straight after a drop inside the list it shows the turn-on bar with **If it appears above, turn on its switch**.

#### Test Execution
> **Feature File:** [MUE-215](app-shell/accessibility-guide.md)
> **Catalog:** [app-shell/accessibility-guide.md](../feature-catalog/app-shell/accessibility-guide.md)

### MUE-216 | Shortcuts screen

#### Description
Escape during a capture keeps the saved dictation key and a captured chord replaces it on the card.

#### Scenario Contract
Prompt: `I want to give dictation a different key and see what happens when I change my mind halfway.`

Needs: none

Desired user-visible outcome: The badge takes the captured chord and Escape leaves the key from step 2 in place.

#### Test Execution
> **Feature File:** [MUE-216](app-shell/shortcuts-screen.md)
> **Catalog:** [app-shell/shortcuts-screen.md](../feature-catalog/app-shell/shortcuts-screen.md)

### MUE-217 | Theme and appearance

#### Description
The **Appearance** pane has no theme or accent choice, the window stays dark when the Mac is set to Light, and controls are neutral while color marks only meaning.

#### Scenario Contract
Prompt: `I want to check that muesli is always dark and looks like Raycast, with gray controls and no blue.`

Needs: none

Desired user-visible outcome: The pane has no theme or accent choice, the window stays dark when the Mac is set to Light, controls are gray or white with no blue or green, sidebar text is not cut off, and the three text levels stay distinct.

#### Test Execution
> **Feature File:** [MUE-217](app-shell/theme.md)
> **Catalog:** [app-shell/theme.md](../feature-catalog/app-shell/theme.md)

### MUE-218 | Sound effects

#### Description
Confirm that the dictation start cue plays only while **Play sound effects** is on.

#### Scenario Contract
Prompt: `I want to switch the dictation sounds off and on and hear the difference when I start dictating.`

Needs: model-download, permission

Desired user-visible outcome: No cue is heard with the switch off and one short cue is heard when a dictation starts with the switch on.

#### Test Execution
> **Feature File:** [MUE-218](app-shell/sound-effects.md)
> **Catalog:** [app-shell/sound-effects.md](../feature-catalog/app-shell/sound-effects.md)

### MUE-219 | App updates

#### Description
Confirm that **Check for Updates…** is disabled in both menus and that **About** points to the menu bar.

#### Scenario Contract
Prompt: `I want to check for an app update and see what this build offers.`

Needs: none

Desired user-visible outcome: The item is greyed in both menus and **About** shows the menu bar guidance in the **Updates** row.

#### Test Execution
> **Feature File:** [MUE-219](app-shell/updates.md)
> **Catalog:** [app-shell/updates.md](../feature-catalog/app-shell/updates.md)

### MUE-220 | What's New in muesli

#### Description
Confirm that the menu command opens the tour at `1 of 12` and that **Next** and **Skip** work.

#### Scenario Contract
Prompt: `I want to open the what's new tour from the menu and step through it.`

Needs: none

Desired user-visible outcome: The callout opens on `1 of 12` and **Next** moves it to `2 of 12` with a **Back** button and **Skip** closes the overlay.

#### Test Execution
> **Feature File:** [MUE-220](app-shell/whats-new.md)
> **Catalog:** [app-shell/whats-new.md](../feature-catalog/app-shell/whats-new.md)

### MUE-221 | Anonymous analytics opt-out

#### Description
Confirm that the analytics opt-out switch keeps its state across pages and a relaunch.

#### Scenario Contract
Prompt: `I want to stop the anonymous analytics and check that my choice is still there after I reopen the app.`

Needs: none

Desired user-visible outcome: The switch stays on after the page is rebuilt and after a relaunch.

#### Test Execution
> **Feature File:** [MUE-221](app-shell/analytics-opt-out.md)
> **Catalog:** [app-shell/analytics-opt-out.md](../feature-catalog/app-shell/analytics-opt-out.md)

### MUE-222 | Privacy mode

#### Description
Confirm that the **Privacy** switch shows the notice about saved activity and pauses Time Turner.

#### Scenario Contract
Prompt: `I want to turn on privacy mode and see what it says it will save.`

Needs: none

Desired user-visible outcome: The notice and the paused Time Turner status appear while the switch is on, survive a page change and clear when it is off.

#### Test Execution
> **Feature File:** [MUE-222](app-shell/privacy-mode.md)
> **Catalog:** [app-shell/privacy-mode.md](../feature-catalog/app-shell/privacy-mode.md)

### MUE-223 | Diagnostic incident reports

#### Description
Confirm that the manual report sheet shows an anonymized report and that both buttons close it.

#### Scenario Contract
Prompt: `I want to open a problem report from the About page and read what it would send.`

Needs: none

Desired user-visible outcome: The sheet shows the anonymized report and its buttons close it, with the browser opening from **Open GitHub Issue**.

#### Test Execution
> **Feature File:** [MUE-223](app-shell/diagnostics.md)
> **Catalog:** [app-shell/diagnostics.md](../feature-catalog/app-shell/diagnostics.md)

### MUE-224 | Local storage usage

#### Description
The Local storage section shows a total size, one row per category and a named list of the downloaded models.

#### Scenario Contract
Prompt: `I want to see how much disk space muesli and its downloaded models use.`

Needs: model-download

Desired user-visible outcome: A total size shows, all seven category rows carry a size and the model row opens into a named list.

#### Test Execution
> **Feature File:** [MUE-224](app-shell/storage-usage.md)
> **Catalog:** [app-shell/storage-usage.md](../feature-catalog/app-shell/storage-usage.md)

### MUE-225 | About screen

#### Description
The About page shows the version and the update guidance, opens the report sheet and reveals the app data folder in Finder.

#### Scenario Contract
Prompt: `I want to read the app version and open the folder that holds my app data.`

Needs: none

Desired user-visible outcome: The version and the guidance show, the report sheet opens and closes with **Not Now** and the Open button reveals the folder printed on the page.

#### Test Execution
> **Feature File:** [MUE-225](app-shell/about-screen.md)
> **Catalog:** [app-shell/about-screen.md](../feature-catalog/app-shell/about-screen.md)

### MUE-226 | Feature tour

#### Description
The menu bar item starts the tour, the callout counts its steps and the skip and close buttons end it.

#### Scenario Contract
Prompt: `I want to replay the walkthrough and move through its steps.`

Needs: none

Desired user-visible outcome: The callout shows its position on every step, **Next** and **Back** change the position and **Skip** plus the close button remove the overlay.

#### Test Execution
> **Feature File:** [MUE-226](app-shell/feature-tour.md)
> **Catalog:** [app-shell/feature-tour.md](../feature-catalog/app-shell/feature-tour.md)

### MUE-227 | Marauder's Map countdown

#### Description
The spoken phrase reveals the countdown row, the preview plays the clip and the menu bar counts the seconds before the fixture event starts.

#### Scenario Contract
Prompt: `I want to unlock the secret meeting countdown and hear it before my next meeting starts.`

Needs: recording, calendar-event, permission

Desired user-visible outcome: The countdown row appears after the phrase, the preview plays a clip and the menu bar counts the last seconds of the fixture event.

#### Test Execution
> **Feature File:** [MUE-227](app-shell/marauders-map.md)
> **Catalog:** [app-shell/marauders-map.md](../feature-catalog/app-shell/marauders-map.md)

### MUE-228 | Shortcuts app actions

#### Description
The Shortcuts app lists all six muesli actions and **Get Last Dictation** returns the words of the newest dictation.

#### Scenario Contract
Prompt: `I want to run muesli actions from a shortcut and read back my last dictation.`

Needs: recording, model-download, permission

Desired user-visible outcome: All six actions are listed and the read action returns the words just dictated, also after muesli quit.

#### Test Execution
> **Feature File:** [MUE-228](app-shell/app-intents.md)
> **Catalog:** [app-shell/app-intents.md](../feature-catalog/app-shell/app-intents.md)

### MUE-229 | Clear history

#### Description
Both buttons ask for confirmation, cancel changes nothing and the confirmed dictation button empties the dictation list.

#### Scenario Contract
Prompt: `I want to clear my saved dictations and check the warning before anything is deleted.`

Needs: recording

Desired user-visible outcome: Each button opens its own named alert, **Cancel** leaves the list as it was and, when step 6 was run, the dictation list is empty afterwards.

#### Test Execution
> **Feature File:** [MUE-229](app-shell/clear-history.md)
> **Catalog:** [app-shell/clear-history.md](../feature-catalog/app-shell/clear-history.md)

### MUE-263 | Main window zoom

#### Description
A zoom scales the main window and nothing else, keeps a running recording, an input method composition and the notes undo stack intact, answers its shortcuts on both layouts and leaves a usable page at 200 percent at the window minimum.

#### Scenario Contract
Prompt: `I want to make the muesli window larger and smaller like a web page, also while a meeting records.`

Needs: recording, permission

Desired user-visible outcome: The recording and its timer run through the zoom with no gap in the transcript, the menu bar menu and the notch pill keep their size, a composition and an undo survive a zoom, the shortcuts work on a US and a non-US layout, and the 200 percent page is usable at the window minimum.

#### Test Execution
> **Feature File:** [MUE-263](app-shell/zoom.md)
> **Catalog:** [app-shell/zoom.md](../feature-catalog/app-shell/zoom.md)

---

## 23. AUTOMATED TEST CROSS-REFERENCE

Each [feature catalog](../feature-catalog/feature-catalog.md) entry names the automated tests of its feature. This playbook covers what those tests cannot see: the installed app on a real Mac.

---

## 24. FEATURE CATALOG CROSS-REFERENCE INDEX

| Feature ID | Feature Name | Category | Feature File |
|---|---|---|---|
| MUE-001 | Dictation hotkey | Dictation | [MUE-001](dictation/dictation-hotkey.md) |
| MUE-002 | Hold to talk | Dictation | [MUE-002](dictation/push-to-talk.md) |
| MUE-003 | Press to toggle | Dictation | [MUE-003](dictation/press-to-toggle.md) |
| MUE-004 | Double-tap dictation | Dictation | [MUE-004](dictation/double-tap-dictation.md) |
| MUE-005 | Live streaming dictation | Dictation | [MUE-005](dictation/streaming-dictation.md) |
| MUE-006 | Watch text appear | Dictation | [MUE-006](dictation/buffered-live-preview.md) |
| MUE-007 | Insert dictated text | Dictation | [MUE-007](dictation/dictation-paste.md) |
| MUE-008 | Custom paste shortcut | Dictation | [MUE-008](dictation/custom-paste-shortcut.md) |
| MUE-009 | Floating recording indicator | Dictation | [MUE-009](dictation/floating-indicator.md) |
| MUE-010 | Notch recording indicator | Dictation | [MUE-010](dictation/notch-indicator.md) |
| MUE-011 | Recording indicator style | Dictation | [MUE-011](dictation/indicator-style.md) |
| MUE-012 | Pause media during dictation | Dictation | [MUE-012](dictation/pause-media-during-dictation.md) |
| MUE-013 | Mute system audio while dictating | Dictation | [MUE-013](dictation/mute-system-audio.md) |
| MUE-014 | App context for dictation | Dictation | [MUE-014](dictation/app-context.md) |
| MUE-015 | Dictations history | Dictation | [MUE-015](dictation/dictations-history.md) |
| MUE-016 | Failed dictation recovery | Dictation | [MUE-016](dictation/failed-dictations.md) |
| MUE-017 | Hosted dictation fallback | Dictation | [MUE-017](dictation/hosted-dictation-fallback.md) |
| MUE-018 | Voice notes | Dictation | [MUE-018](dictation/voice-notes.md) |
| MUE-019 | Microphone selection | Dictation | [MUE-019](dictation/microphone-selection.md) |
| MUE-020 | Models page | Transcription models | [MUE-020](transcription-models/models-page.md) |
| MUE-021 | Model downloads | Transcription models | [MUE-021](transcription-models/model-downloads.md) |
| MUE-022 | MedASR license terms | Transcription models | [MUE-022](transcription-models/med-asr-terms.md) |
| MUE-023 | Parakeet speech backend | Transcription models | [MUE-023](transcription-models/parakeet-backend.md) |
| MUE-024 | Whisper speech backend | Transcription models | [MUE-024](transcription-models/whisper-backend.md) |
| MUE-025 | Qwen3 ASR backend | Transcription models | [MUE-025](transcription-models/qwen3-backend.md) |
| MUE-026 | Bodhan speech backend | Transcription models | [MUE-026](transcription-models/bodhan-backend.md) |
| MUE-027 | Nemotron streaming backend | Transcription models | [MUE-027](transcription-models/nemotron-backend.md) |
| MUE-028 | Cohere Transcribe backend | Transcription models | [MUE-028](transcription-models/cohere-backend.md) |
| MUE-029 | SenseVoice backend | Transcription models | [MUE-029](transcription-models/sense-voice-backend.md) |
| MUE-030 | MedASR backend | Transcription models | [MUE-030](transcription-models/med-asr-backend.md) |
| MUE-031 | Apple Speech backend | Transcription models | [MUE-031](transcription-models/apple-speech-backend.md) |
| MUE-032 | Gemma audio backend | Transcription models | [MUE-032](transcription-models/gemma-audio-backend.md) |
| MUE-033 | OpenAI dictation backend | Transcription models | [MUE-033](transcription-models/openai-dictation-backend.md) |
| MUE-034 | OpenRouter dictation backend | Transcription models | [MUE-034](transcription-models/openrouter-dictation-backend.md) |
| MUE-035 | Whisper language | Transcription models | [MUE-035](transcription-models/whisper-language.md) |
| MUE-036 | Bodhan language | Transcription models | [MUE-036](transcription-models/bodhan-language.md) |
| MUE-037 | Start and stop a meeting recording | Meeting recording | [MUE-037](meeting-recording/start-stop-meeting.md) |
| MUE-038 | Meeting microphone capture | Meeting recording | [MUE-038](meeting-recording/meeting-microphone.md) |
| MUE-039 | System audio capture | Meeting recording | [MUE-039](meeting-recording/system-audio-capture.md) |
| MUE-040 | Core Audio tap capture | Meeting recording | [MUE-040](meeting-recording/core-audio-tap.md) |
| MUE-041 | Live transcript | Meeting recording | [MUE-041](meeting-recording/live-transcript.md) |
| MUE-042 | Transcript beside the indicator | Meeting recording | [MUE-042](meeting-recording/floating-transcript.md) |
| MUE-043 | Pause and resume a recording | Meeting recording | [MUE-043](meeting-recording/pause-resume-recording.md) |
| MUE-044 | Screen recording of a meeting | Meeting recording | [MUE-044](meeting-recording/screen-recording.md) |
| MUE-045 | Choose the screen to record | Meeting recording | [MUE-045](meeting-recording/screen-source-picker.md) |
| MUE-046 | Echo cancellation | Meeting recording | [MUE-046](meeting-recording/echo-cancellation.md) |
| MUE-047 | Speaker labels | Meeting recording | [MUE-047](meeting-recording/speaker-labels.md) |
| MUE-048 | Identify in-room speakers | Meeting recording | [MUE-048](meeting-recording/diarize-microphone.md) |
| MUE-049 | Speaker labeling failure signal | Meeting recording | [MUE-049](meeting-recording/system-diarization-failure.md) |
| MUE-050 | Save the meeting recording | Meeting recording | [MUE-050](meeting-recording/recording-save-policy.md) |
| MUE-051 | Import an audio file | Meeting recording | [MUE-051](meeting-recording/audio-file-import.md) |
| MUE-052 | Chunk cut waits for the speech end | Meeting recording | [MUE-052](meeting-recording/forced-chunk-rotation.md) |
| MUE-053 | Quick note meeting | Meeting recording | [MUE-053](meeting-recording/quick-note.md) |
| MUE-054 | Follow-up meeting | Meeting recording | [MUE-054](meeting-recording/follow-up-meeting.md) |
| MUE-055 | Resume a finished meeting | Meeting recording | [MUE-055](meeting-recording/resume-meeting.md) |
| MUE-056 | Discard a recording | Meeting recording | [MUE-056](meeting-recording/discard-recording.md) |
| MUE-057 | Recording file format | Meeting recording | [MUE-057](meeting-recording/recording-format.md) |
| MUE-058 | Microphone recovery | Meeting recording | [MUE-058](meeting-recording/microphone-recovery.md) |
| MUE-059 | Meeting detection | Meeting detection | [MUE-059](meeting-detection/meeting-detection-signals.md) |
| MUE-060 | Browser call detection | Meeting detection | [MUE-060](meeting-detection/browser-meeting-activity.md) |
| MUE-061 | Camera activity detection | Meeting detection | [MUE-061](meeting-detection/camera-activity.md) |
| MUE-062 | Microphone activity detection | Meeting detection | [MUE-062](meeting-detection/microphone-activity.md) |
| MUE-063 | App audio attribution | Meeting detection | [MUE-063](meeting-detection/audio-attribution.md) |
| MUE-064 | Detected meeting prompt | Meeting detection | [MUE-064](meeting-detection/detection-notification.md) |
| MUE-065 | Detected meeting notifications | Meeting detection | [MUE-065](meeting-detection/detection-notification-setting.md) |
| MUE-066 | Mute detection for an app | Meeting detection | [MUE-066](meeting-detection/mute-detection-apps.md) |
| MUE-067 | Auto-record detected meetings | Meeting detection | [MUE-067](meeting-detection/auto-record-detected.md) |
| MUE-068 | Stop recording when a meeting ends | Meeting detection | [MUE-068](meeting-detection/auto-stop-meeting.md) |
| MUE-069 | Calendar monitoring | Meeting detection | [MUE-069](meeting-detection/calendar-monitor.md) |
| MUE-070 | Calendar access | Meeting detection | [MUE-070](meeting-detection/calendar-access.md) |
| MUE-071 | Include or hide calendars | Meeting detection | [MUE-071](meeting-detection/calendar-include-hide.md) |
| MUE-072 | Upcoming meetings window | Meeting detection | [MUE-072](meeting-detection/upcoming-meetings-window.md) |
| MUE-073 | Scheduled meeting reminders | Meeting detection | [MUE-073](meeting-detection/scheduled-meeting-notifications.md) |
| MUE-074 | Calendar auto-record | Meeting detection | [MUE-074](meeting-detection/calendar-auto-record.md) |
| MUE-075 | Default join action | Meeting detection | [MUE-075](meeting-detection/meeting-join-action.md) |
| MUE-076 | Upcoming meetings in the menu bar | Meeting detection | [MUE-076](meeting-detection/upcoming-in-menu-bar.md) |
| MUE-077 | Google Calendar account | Meeting detection | [MUE-077](meeting-detection/google-calendar-account.md) |
| MUE-078 | Meetings with a link only | Meeting detection | [MUE-078](meeting-detection/meeting-links-only.md) |
| MUE-079 | Meetings screen | Meetings library | [MUE-079](meetings-library/meetings-screen.md) |
| MUE-080 | Meeting folders | Meetings library | [MUE-080](meetings-library/meeting-folders.md) |
| MUE-081 | Meeting list filters | Meetings library | [MUE-081](meetings-library/meeting-filters.md) |
| MUE-082 | Meeting detail view | Meetings library | [MUE-082](meetings-library/meeting-detail.md) |
| MUE-083 | Meeting notes editing | Meetings library | [MUE-083](meetings-library/meeting-notes.md) |
| MUE-084 | Rich text notes editor | Meetings library | [MUE-084](meetings-library/rich-text-editor.md) |
| MUE-085 | Meeting transcript view | Meetings library | [MUE-085](meetings-library/transcript-view.md) |
| MUE-086 | Meeting participants | Meetings library | [MUE-086](meetings-library/meeting-participants.md) |
| MUE-087 | Save a participant as a contact | Meetings library | [MUE-087](meetings-library/meeting-contacts.md) |
| MUE-088 | Recording player | Meetings library | [MUE-088](meetings-library/recording-player.md) |
| MUE-089 | Re-transcribe a recording | Meetings library | [MUE-089](meetings-library/re-transcription.md) |
| MUE-090 | Rename a meeting | Meetings library | [MUE-090](meetings-library/meeting-title-edit.md) |
| MUE-091 | People directory | Meetings library | [MUE-091](meetings-library/people-directory.md) |
| MUE-092 | Related meetings | Meetings library | [MUE-092](meetings-library/related-meetings.md) |
| MUE-093 | Meeting video playback | Meetings library | [MUE-093](meetings-library/meeting-media.md) |
| MUE-094 | Meeting notes by a model | Summaries and templates | [MUE-094](summaries-and-templates/meeting-summary.md) |
| MUE-095 | Meeting summary backend | Summaries and templates | [MUE-095](summaries-and-templates/summary-backend.md) |
| MUE-096 | Sign in with ChatGPT | Summaries and templates | [MUE-096](summaries-and-templates/chatgpt-sign-in.md) |
| MUE-097 | Connect OpenRouter | Summaries and templates | [MUE-097](summaries-and-templates/openrouter-connect.md) |
| MUE-098 | Custom LLM endpoint | Summaries and templates | [MUE-098](summaries-and-templates/custom-llm-endpoint.md) |
| MUE-099 | Ollama and LM Studio servers | Summaries and templates | [MUE-099](summaries-and-templates/local-llm-servers.md) |
| MUE-100 | Summary thinking level | Summaries and templates | [MUE-100](summaries-and-templates/summary-reasoning.md) |
| MUE-101 | Summary retries | Summaries and templates | [MUE-101](summaries-and-templates/summary-retries.md) |
| MUE-102 | Summary output language | Summaries and templates | [MUE-102](summaries-and-templates/summary-output-language.md) |
| MUE-103 | Transcript length guard | Summaries and templates | [MUE-103](summaries-and-templates/summary-transcript-cap.md) |
| MUE-104 | Meeting note templates | Summaries and templates | [MUE-104](summaries-and-templates/meeting-templates.md) |
| MUE-105 | Templates manager | Summaries and templates | [MUE-105](summaries-and-templates/templates-manager.md) |
| MUE-106 | Export and import templates | Summaries and templates | [MUE-106](summaries-and-templates/template-export-import.md) |
| MUE-107 | Re-summarize a meeting | Summaries and templates | [MUE-107](summaries-and-templates/resummarize.md) |
| MUE-108 | Claude Code summaries | Summaries and templates | [MUE-108](summaries-and-templates/claude-code-backend.md) |
| MUE-109 | Anthropic API summaries | Summaries and templates | [MUE-109](summaries-and-templates/anthropic-api.md) |
| MUE-110 | OpenAI API summaries | Summaries and templates | [MUE-110](summaries-and-templates/openai-api.md) |
| MUE-111 | On-device summary model | Summaries and templates | [MUE-111](summaries-and-templates/on-device-summary-model.md) |
| MUE-112 | Chat about meetings | Meeting chat | [MUE-112](meeting-chat/meeting-chat.md) |
| MUE-113 | Chat scope | Meeting chat | [MUE-113](meeting-chat/chat-scope.md) |
| MUE-114 | Chat citations | Meeting chat | [MUE-114](meeting-chat/chat-citations.md) |
| MUE-115 | Chat attachments | Meeting chat | [MUE-115](meeting-chat/chat-attachments.md) |
| MUE-116 | Chat model choice | Meeting chat | [MUE-116](meeting-chat/chat-model-picker.md) |
| MUE-117 | Chat quick actions | Meeting chat | [MUE-117](meeting-chat/chat-quick-actions.md) |
| MUE-118 | Chat library and document tools | Meeting chat | [MUE-118](meeting-chat/chat-tools.md) |
| MUE-119 | Export a chat answer | Meeting chat | [MUE-119](meeting-chat/chat-export.md) |
| MUE-120 | Chat passage retrieval | Meeting chat | [MUE-120](meeting-chat/chat-retrieval.md) |
| MUE-121 | Chat sessions | Meeting chat | [MUE-121](meeting-chat/chat-sessions.md) |
| MUE-122 | Dictionary in meeting transcripts | Dictionary | [MUE-122](dictionary/meeting-custom-words.md) |
| MUE-123 | Vocabulary prompt for meeting models | Dictionary | [MUE-123](dictionary/whisper-meeting-vocabulary.md) |
| MUE-124 | Dictionary screen | Dictionary | [MUE-124](dictionary/dictionary-screen.md) |
| MUE-125 | Custom word matching | Dictionary | [MUE-125](dictionary/word-matching.md) |
| MUE-126 | Matching threshold | Dictionary | [MUE-126](dictionary/matching-threshold.md) |
| MUE-127 | Word replacements | Dictionary | [MUE-127](dictionary/replacements.md) |
| MUE-128 | Import and export the dictionary | Dictionary | [MUE-128](dictionary/dictionary-import-export.md) |
| MUE-129 | Word suggestions from corrections | Dictionary | [MUE-129](dictionary/dictionary-suggestions.md) |
| MUE-130 | Dictionary search, sort and filters | Dictionary | [MUE-130](dictionary/dictionary-search-sort.md) |
| MUE-131 | Dictionary tags | Dictionary | [MUE-131](dictionary/dictionary-tags.md) |
| MUE-132 | Dictionary bulk actions | Dictionary | [MUE-132](dictionary/dictionary-bulk-actions.md) |
| MUE-133 | AI transcript cleanup | Transcript cleanup | [MUE-133](transcript-cleanup/transcript-cleanup.md) |
| MUE-134 | Filler word removal | Transcript cleanup | [MUE-134](transcript-cleanup/filler-words.md) |
| MUE-135 | Cleanup prompts manager | Transcript cleanup | [MUE-135](transcript-cleanup/cleanup-prompts.md) |
| MUE-136 | Cleanup model source | Transcript cleanup | [MUE-136](transcript-cleanup/cleanup-source.md) |
| MUE-137 | On-device cleanup model | Transcript cleanup | [MUE-137](transcript-cleanup/on-device-cleanup-model.md) |
| MUE-138 | Cleanup thinking level | Transcript cleanup | [MUE-138](transcript-cleanup/cleanup-thinking.md) |
| MUE-139 | Per-app dictation formatting | Transcript cleanup | [MUE-139](transcript-cleanup/app-formatting.md) |
| MUE-140 | Formatting by app settings | Transcript cleanup | [MUE-140](transcript-cleanup/app-formatting-settings.md) |
| MUE-141 | Global search panel | Search and insights | [MUE-141](search-and-insights/global-search.md) |
| MUE-142 | Search results view | Search and insights | [MUE-142](search-and-insights/search-results.md) |
| MUE-143 | Timeline | Search and insights | [MUE-143](search-and-insights/timeline.md) |
| MUE-144 | Insights | Search and insights | [MUE-144](search-and-insights/insights.md) |
| MUE-145 | Share insights | Search and insights | [MUE-145](search-and-insights/insights-share.md) |
| MUE-146 | Word analytics | Search and insights | [MUE-146](search-and-insights/word-analytics.md) |
| MUE-147 | Insights word analysis | Search and insights | [MUE-147](search-and-insights/insights-word-analysis.md) |
| MUE-148 | Contribution milestone prompt | Search and insights | [MUE-148](search-and-insights/contribution-milestone.md) |
| MUE-149 | Time Turner screen history | Screen memory | [MUE-149](screen-memory/time-turner.md) |
| MUE-150 | Memory explorer | Screen memory | [MUE-150](screen-memory/memory-explorer.md) |
| MUE-151 | Daily recaps | Screen memory | [MUE-151](screen-memory/time-turner-recaps.md) |
| MUE-152 | Recap to-dos | Screen memory | [MUE-152](screen-memory/time-turner-todos.md) |
| MUE-153 | Time Turner settings | Screen memory | [MUE-153](screen-memory/time-turner-settings.md) |
| MUE-154 | Screenshot retention | Screen memory | [MUE-154](screen-memory/time-turner-retention.md) |
| MUE-155 | Screen history capture | Screen memory | [MUE-155](screen-memory/screen-history-capture.md) |
| MUE-156 | Vidshot capture | Screen memory | [MUE-156](screen-memory/vidshot-capture.md) |
| MUE-157 | Vidshot gallery | Screen memory | [MUE-157](screen-memory/vidshot-gallery.md) |
| MUE-158 | Draw on a capture | Screen memory | [MUE-158](screen-memory/vidshot-annotation.md) |
| MUE-159 | Scheduled recaps | Screen memory | [MUE-159](screen-memory/recap-schedule.md) |
| MUE-160 | Excluded apps | Screen memory | [MUE-160](screen-memory/time-turner-exclusions.md) |
| MUE-161 | Inline typing suggestions | Typing suggestions | [MUE-161](typing-suggestions/cotypist-suggestions.md) |
| MUE-162 | Suggestion model | Typing suggestions | [MUE-162](typing-suggestions/cotypist-engine.md) |
| MUE-163 | Add the Cotypist input source | Typing suggestions | [MUE-163](typing-suggestions/cotypist-setup.md) |
| MUE-164 | Keep suggestions quiet in apps | Typing suggestions | [MUE-164](typing-suggestions/cotypist-quiet-apps.md) |
| MUE-165 | Suggestion length and frequency | Typing suggestions | [MUE-165](typing-suggestions/cotypist-shaping.md) |
| MUE-166 | Computer use agent | Computer use | [MUE-166](computer-use/computer-use-agent.md) |
| MUE-167 | Computer use actions | Computer use | [MUE-167](computer-use/computer-use-tools.md) |
| MUE-168 | Cursor overlay | Computer use | [MUE-168](computer-use/computer-use-cursor.md) |
| MUE-169 | Questions during a run | Computer use | [MUE-169](computer-use/computer-use-questions.md) |
| MUE-170 | Computer use settings | Computer use | [MUE-170](computer-use/computer-use-settings.md) |
| MUE-171 | On-device planner | Computer use | [MUE-171](computer-use/computer-use-local-planner.md) |
| MUE-172 | Quill rewrites selected text | Computer use | [MUE-172](computer-use/quill-rewrite.md) |
| MUE-173 | Quill assistant window | Computer use | [MUE-173](computer-use/quill-assistant.md) |
| MUE-174 | Quill instruction preview | Computer use | [MUE-174](computer-use/quill-instruction-preview.md) |
| MUE-175 | Browser automation | Computer use | [MUE-175](computer-use/computer-use-browser.md) |
| MUE-176 | Export a meeting | Export and hooks | [MUE-176](export-and-hooks/meeting-export.md) |
| MUE-177 | Automatic Markdown export | Export and hooks | [MUE-177](export-and-hooks/auto-export.md) |
| MUE-178 | Post-meeting hook | Export and hooks | [MUE-178](export-and-hooks/meeting-hook.md) |
| MUE-179 | Import from Granola | Export and hooks | [MUE-179](export-and-hooks/granola-import.md) |
| MUE-180 | iCloud sync | Export and hooks | [MUE-180](export-and-hooks/icloud-sync.md) |
| MUE-181 | Sync with iPhone or iPad | Export and hooks | [MUE-181](export-and-hooks/iphone-bridge.md) |
| MUE-182 | Record origin badge | Export and hooks | [MUE-182](export-and-hooks/sync-origin.md) |
| MUE-183 | Show the command spec | Command line | [MUE-183](command-line/spec.md) |
| MUE-184 | Show resolved paths | Command line | [MUE-184](command-line/info.md) |
| MUE-185 | Read model terms | Command line | [MUE-185](command-line/model-terms.md) |
| MUE-186 | Transcribe an audio file | Command line | [MUE-186](command-line/transcribe.md) |
| MUE-187 | List meetings | Command line | [MUE-187](command-line/meetings-list.md) |
| MUE-188 | Get a meeting | Command line | [MUE-188](command-line/meetings-get.md) |
| MUE-189 | Search meetings | Command line | [MUE-189](command-line/meetings-search.md) |
| MUE-190 | Update meeting notes | Command line | [MUE-190](command-line/meetings-update-notes.md) |
| MUE-191 | List dictations | Command line | [MUE-191](command-line/dictations-list.md) |
| MUE-192 | Get a dictation | Command line | [MUE-192](command-line/dictations-get.md) |
| MUE-193 | Search screen history | Command line | [MUE-193](command-line/time-turner-search.md) |
| MUE-194 | Get a screen capture | Command line | [MUE-194](command-line/time-turner-get.md) |
| MUE-195 | Read screen history | Command line | [MUE-195](command-line/time-turner-history.md) |
| MUE-196 | List Vidshot captures | Command line | [MUE-196](command-line/captures-list.md) |
| MUE-197 | Get a Vidshot capture | Command line | [MUE-197](command-line/captures-get.md) |
| MUE-198 | Read capture frames | Command line | [MUE-198](command-line/captures-frames.md) |
| MUE-199 | Render a capture span | Command line | [MUE-199](command-line/captures-zoom.md) |
| MUE-200 | Sample history | Command line | [MUE-200](command-line/history-sample.md) |
| MUE-201 | Read a history record | Command line | [MUE-201](command-line/history-read.md) |
| MUE-202 | List skills | Command line | [MUE-202](command-line/skills-list.md) |
| MUE-203 | Get a skill | Command line | [MUE-203](command-line/skills-get.md) |
| MUE-204 | Menu bar menu | App shell | [MUE-204](app-shell/menu-bar-menu.md) |
| MUE-205 | Menu bar icon | App shell | [MUE-205](app-shell/menu-bar-icon.md) |
| MUE-206 | Dashboard window | App shell | [MUE-206](app-shell/dashboard-window.md) |
| MUE-207 | Sidebar navigation | App shell | [MUE-207](app-shell/sidebar.md) |
| MUE-208 | Reorder sidebar items | App shell | [MUE-208](app-shell/sidebar-order.md) |
| MUE-209 | Settings window and panes | App shell | [MUE-209](app-shell/settings-window.md) |
| MUE-210 | Launch at login | App shell | [MUE-210](app-shell/launch-at-login.md) |
| MUE-211 | Application menus | App shell | [MUE-211](app-shell/app-menus.md) |
| MUE-212 | Onboarding | App shell | [MUE-212](app-shell/onboarding.md) |
| MUE-213 | Onboarding permission gate | App shell | [MUE-213](app-shell/onboarding-permissions.md) |
| MUE-214 | Permissions settings | App shell | [MUE-214](app-shell/permissions.md) |
| MUE-215 | Permission drag guide | App shell | [MUE-215](app-shell/accessibility-guide.md) |
| MUE-216 | Shortcuts screen | App shell | [MUE-216](app-shell/shortcuts-screen.md) |
| MUE-217 | Theme and appearance | App shell | [MUE-217](app-shell/theme.md) |
| MUE-218 | Sound effects | App shell | [MUE-218](app-shell/sound-effects.md) |
| MUE-219 | App updates | App shell | [MUE-219](app-shell/updates.md) |
| MUE-220 | What's New in muesli | App shell | [MUE-220](app-shell/whats-new.md) |
| MUE-221 | Anonymous analytics opt-out | App shell | [MUE-221](app-shell/analytics-opt-out.md) |
| MUE-222 | Privacy mode | App shell | [MUE-222](app-shell/privacy-mode.md) |
| MUE-223 | Diagnostic incident reports | App shell | [MUE-223](app-shell/diagnostics.md) |
| MUE-224 | Local storage usage | App shell | [MUE-224](app-shell/storage-usage.md) |
| MUE-225 | About screen | App shell | [MUE-225](app-shell/about-screen.md) |
| MUE-226 | Feature tour | App shell | [MUE-226](app-shell/feature-tour.md) |
| MUE-227 | Marauder's Map countdown | App shell | [MUE-227](app-shell/marauders-map.md) |
| MUE-228 | Shortcuts app actions | App shell | [MUE-228](app-shell/app-intents.md) |
| MUE-229 | Clear history | App shell | [MUE-229](app-shell/clear-history.md) |
| MUE-230 | Voice memory | Meeting recording | [MUE-230](meeting-recording/voice-memory.md) |
| MUE-231 | Automatic speaker naming | Meeting recording | [MUE-231](meeting-recording/automatic-speaker-naming.md) |
| MUE-232 | Live speaker names | Meeting recording | [MUE-232](meeting-recording/live-speaker-names.md) |
| MUE-233 | Name a speaker | Meetings library | [MUE-233](meetings-library/name-a-speaker.md) |
| MUE-234 | Speaker name suggestions | Meetings library | [MUE-234](meetings-library/speaker-name-suggestions.md) |
| MUE-235 | Speaker names in exports, summaries and chat | Meetings library | [MUE-235](meetings-library/speaker-names-in-outputs.md) |
| MUE-236 | Speaker names after a re-transcription | Meetings library | [MUE-236](meetings-library/re-transcription-speaker-names.md) |
| MUE-237 | Review older meetings for speaker names | Meetings library | [MUE-237](meetings-library/older-meeting-speaker-review.md) |
| MUE-238 | People page | Meetings library | [MUE-238](meetings-library/people-page.md) |
| MUE-239 | Voice samples of a person | Meetings library | [MUE-239](meetings-library/voice-samples.md) |
| MUE-240 | Forget stored voices | Meetings library | [MUE-240](meetings-library/forget-voices.md) |
| MUE-241 | Voice match calibration | Meetings library | [MUE-241](meetings-library/voice-match-calibration.md) |
| MUE-242 | List people for speaker naming | Command line | [MUE-242](command-line/speakers-people.md) |
| MUE-243 | Show the speakers of a meeting | Command line | [MUE-243](command-line/speakers-show.md) |
| MUE-244 | Name a speaker label | Command line | [MUE-244](command-line/speakers-assign.md) |
| MUE-245 | Rename a speaker label | Command line | [MUE-245](command-line/speakers-rename.md) |
| MUE-246 | Clear a speaker name | Command line | [MUE-246](command-line/speakers-clear.md) |
| MUE-247 | Accept a speaker suggestion | Command line | [MUE-247](command-line/speakers-accept.md) |
| MUE-248 | Reject a speaker suggestion | Command line | [MUE-248](command-line/speakers-reject.md) |
| MUE-249 | Run the older meetings speaker review | Command line | [MUE-249](command-line/speakers-review-run.md) |
| MUE-250 | List speaker review batches | Command line | [MUE-250](command-line/speakers-review-list.md) |
| MUE-251 | Show a speaker review batch | Command line | [MUE-251](command-line/speakers-review-show.md) |
| MUE-252 | Accept a speaker review batch | Command line | [MUE-252](command-line/speakers-review-accept.md) |
| MUE-253 | Reject a speaker review batch | Command line | [MUE-253](command-line/speakers-review-reject.md) |
| MUE-254 | Undo a speaker review batch | Command line | [MUE-254](command-line/speakers-review-undo.md) |
| MUE-255 | List dictionary words | Command line | [MUE-255](command-line/dictionary-list.md) |
| MUE-256 | Show a dictionary word | Command line | [MUE-256](command-line/dictionary-show.md) |
| MUE-257 | Add dictionary words | Command line | [MUE-257](command-line/dictionary-add.md) |
| MUE-258 | Edit dictionary words | Command line | [MUE-258](command-line/dictionary-edit.md) |
| MUE-259 | Remove dictionary words | Command line | [MUE-259](command-line/dictionary-remove.md) |
| MUE-260 | Import a dictionary file | Command line | [MUE-260](command-line/dictionary-import.md) |
| MUE-261 | Export the dictionary | Command line | [MUE-261](command-line/dictionary-export.md) |
| MUE-262 | Try the dictionary on a text | Command line | [MUE-262](command-line/dictionary-apply.md) |
| MUE-263 | Main window zoom | App shell | [MUE-263](app-shell/zoom.md) |
| MUE-264 | Remove an unused person | Command line | [MUE-264](command-line/speakers-remove-person.md) |
| MUE-265 | Automatic full pass after a meeting | Meetings library | [MUE-265](meetings-library/automatic-full-pass.md) |
| MUE-266 | Granite Speech backend | Transcription models | [MUE-266](transcription-models/granite-speech-backend.md) |
| MUE-267 | Voxtral backend | Transcription models | [MUE-267](transcription-models/voxtral-backend.md) |
| MUE-268 | Today overview | Meetings library | [MUE-268](meetings-library/today-overview.md) |
| MUE-269 | Meetings list keyboard and actions | Meetings library | [MUE-269](meetings-library/meetings-list-keyboard.md) |
