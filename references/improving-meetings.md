---
title: "Improving Muesli Meetings"
description: "How to check a recorded meeting, get a corrected reading of its audio, compare transcription models, name speakers on evidence and review the summary, without ever rewriting the stored transcript."
trigger_phrases:
  - "improve a meeting transcript"
  - "label speakers in muesli"
  - "name speakers in past meetings"
  - "improve the meeting summary"
  - "best transcription model for muesli"
importance_tier: important
contextType: implementation
version: 1.0.0.0
---

# Improving Muesli Meetings

Five workflows for one meeting after it is recorded: check it, read it better, compare models, name the speakers, review the summary. The stored transcript is evidence and stays as Muesli wrote it.

---

## 1. OVERVIEW

### Purpose

Turns "the transcript is bad" or "who said this?" into a checked, reversible procedure. The output is a better summary in Muesli and a clear report to the operator, never an edited transcript.

### When to Use

"Improve the notes of X", "label the speakers", "the transcript is garbled", "which transcription model is best", "check this summary". Vocabulary across many meetings is [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) §5; the folder tree is [`filing.md`](./filing.md) §4.

---

## 2. RULES

- `raw_transcript` is read only. The skill's boundary forbids editing it, and the app has no supported path for it.
- A reading copy is written to `$TMPDIR` and deleted when the work is done. It is saved as a meeting only on the operator's yes (`--save-meeting` makes a second meeting).
- `muesli-cli` in this file stands for `/Applications/Muesli.app/Contents/MacOS/muesli-cli`, which is not on `PATH`. Type the full path or set `CLI="/Applications/Muesli.app/Contents/MacOS/muesli-cli"` and use `"$CLI"`.
- Before `update-notes`, save the current summary to `"$HOME/Library/Application Support/Muesli/notes-backup-ID-YYYY-MM-DD.md"`. After it, read the meeting back and compare.
- A name goes on a line only with evidence from §5. When evidence is missing, the line stays unnamed and the summary says so.
- Re-transcribing or re-summarizing in the app replaces the transcript or the summary. It waits for the operator's yes, and imported meetings are never re-transcribed (settled 2026-11-28). With the yes, a session can drive it (§4).
- Every change gets a dated line in [`history-and-open-items.md`](./history-and-open-items.md).

---

## 3. CHECK A MEETING

Set `DB="$HOME/Library/Application Support/Muesli/muesli.db"` first. The quotes keep the space in the path, and `$HOME` expands where a quoted `~` would not.

Read it with `muesli-cli meetings get ID` (or `--format json` through Python), then answer these before changing anything:

| Signal | How to read it | What it means |
|---|---|---|
| Notes state | `notesState` is `structured_notes`, `raw_transcript_fallback` or `missing` | Anything but structured means the summary did not run; say so |
| Speaker labels | `sqlite3 -readonly "$DB" "select raw_transcript from meetings where id=ID" \| sed -nE 's/^\[[0-9:]+\] ([^:]+):.*/\1/p' \| sort \| uniq -c` | Many `Multiple speakers` lines or more labels than people means diarization merged or split voices |
| Doubled lines | The same words under `Local speaker N` and `Speaker N` within seconds | Call audio played through the laptop speakers; the app's own hint is headphones |
| Vocabulary misses | `python3 -I scripts/vocabulary.py scan --from DAY --to DAY` | Names the app misheard, which custom words did not fix (they do not reach meetings) |
| Summary hedges | `Speaker N`, `apparently`, `Owner not named`, `unclear` in `formattedNotes` | The places §5 and §6 can improve |

Muesli may finish its speaker pass and regenerate a summary after a meeting ends, so read the meeting again before acting on an earlier read.

---

## 4. TRANSCRIPTS

### Corrected Reading Copy

The CLI transcribes the saved recording again, applies the vocabulary and prints clean text without speaker labels. Use it for what was said, and the stored transcript for who and when.

```bash
python3 -I scripts/vocabulary.py export --output "$TMPDIR/muesli-dictionary.json"
/Applications/Muesli.app/Contents/MacOS/muesli-cli transcribe "<savedRecordingPath>" --dictionary "$TMPDIR/muesli-dictionary.json" --format markdown --output "$TMPDIR/meeting-ID-reading.md"
```

Delete both files when done. A 70-second clip took under a second; a long meeting takes longer but stays on the Mac.

### Compare Models On A Clip

To answer "which model is best for our meetings", measure on the operator's own audio:

1. Cut a clip around a known hard passage (names, crosstalk). `afconvert -f WAVE -d LEI16@16000 -c 1 REC.m4a "$TMPDIR/full.wav"`, then copy the PCM bytes of the wanted seconds into a new wav with Python's `wave` module (the converted file uses the extensible WAV header, so read the `data` chunk directly).
2. Run each candidate with the dictionary: `muesli-cli transcribe "$TMPDIR/clip.wav" --format json --model NAME --dictionary "$TMPDIR/muesli-dictionary.json"`.
3. Compare the texts side by side for names, product terms and sentence sense. Report the excerpts, not a verdict from one clip.

Measured on 2026-12-01, a 70-second clip of the Direction Switch daily at 235 s: every model read "Michel" with the dictionary. `cohere-transcribe` wrote "put it on dev", `parakeet-unified` "put it on there", `parakeet-v3` "put it on dev" with filler kept, `apple-speech` misheard more, such as "WWF". One clip decides nothing; three or more from different meetings do.

Measured on 2026-12-01 on three more 60-second clips, each starting 10 s before the first team name after two minutes, with the dictionary:

- **Brand Integration (141)**: `cohere-transcribe` wrote "every important entry point" and "new Barter deals". `parakeet-unified` wrote "energy point", "Borters", "new party deals" and "a brand new deborter". `parakeet-v3` wrote "workers" and kept the fillers.
- **Product prios weekly (137)**: `parakeet-unified` dropped words ("we can't really create a profile"). `parakeet-v3` and `cohere-transcribe` kept "we can't release create a profile" and "doesn't have to be blocked".
- **Side quest daily (135)**: `cohere-transcribe` wrote "after on submission", which the next sentence confirms. The Parakeet models wrote "after consolation" and "after consummation". `cohere-transcribe` repeated one phrase once.

Across all four clips `cohere-transcribe` got the most product terms right, at about 7 s per minute of audio against under 1 s for Parakeet. Every model wrote "Michel" with the dictionary, which meetings in the app do not get.

`cohere-transcribe` cannot be the meeting model ([`cli-capabilities.md`](./cli-capabilities.md) §4), so it serves reading copies only. The same three clips through `whisper-large-turbo`, which meetings allow, on 2026-12-01:

- **141**: "new Barter deals" and "a brand new Barter", the best Barter terms of any model, but still "energy points" and "bargers".
- **137**: "we can't release creator profile", the only model to get that phrase, and "blogging" for blocked.
- **135**: the first half came out as German, a translation of what was said. The second half was right.

One clip in three changed language, which rules Whisper out for meetings unattended. Among the meeting models, `parakeet-v3` beat `parakeet-unified` on two of three clips, and on 2026-12-02 the operator made it the meeting model.

Changing the meeting model is a setting: the operator picks it in Muesli's settings, or a session changes `meeting_transcription_backend` per the closed-app procedure in [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) §3. It affects new meetings only.

### Re-transcribe In The App

Only on the operator's yes and never for an imported meeting. It replaces the transcript and regenerates the summary; written notes are kept. Save the summary and the transcript first, as in §2, and take a database backup.

The meeting's header has a **Re-transcribe** menu listing the meeting models (Apple Speech, Parakeet Unified, Parakeet v3, Whisper Large Turbo). Picking one asks "Re-transcribe saved recording?" with **Re-transcribe** and **Cancel**. Processing takes about a minute for a half-hour meeting and continues while you navigate, but not after quitting Muesli. `meeting_status` reads `processing` until it is done.

A session can do it without the operator's clicks, through Code Mode's `peekaboo` manual (Peekaboo, macOS accessibility). In one `call_tool_chain`, `see` the Muesli window, click the meeting's "Open meeting" row by its date line, click **Re-transcribe** and then the model's menu item. Peekaboo's background mode will not press a button in a dialog, so confirm the sheet through System Events: `tell application "System Events" to tell process "Muesli" to click (first button of sheet 1 of window 1 whose description is "Re-transcribe")`. Check the open meeting's date line before confirming, then poll the database until the status is back to `completed`.

Measured on 2026-12-03 on the 14 meetings recorded in the app since 2026-11-30, all re-transcribed with `parakeet-v3`:

- A live recording transcribes the microphone and the call audio separately, so a call heard through the laptop's speakers appears twice, under `Local speaker N` and `Speaker N` within seconds. Re-transcribing the saved recording, one mixed file, removes the doubles: word counts fell by a third to a half, evenly across the meeting, with nothing lost at the end.
- The timestamps change from clock time (`[16:52:03]`) to time into the recording (`[00:03:45]`), and the split between the operator's microphone and the call is lost: many lines read `Multiple speakers`.
- Re-transcribing writes no new export and does not run the post-meeting hook.

---

## 5. SPEAKER NAMES

Muesli labels voices `Speaker N`, `Local speaker N`, `Multiple speakers` or `You`. Upstream Muesli cannot rename them (roadmap issue #638). The fork names a label through the meeting's label menu in the app and through `muesli-cli speakers`, the procedure under Name Speakers In Past Meetings below. A name in the summary still needs the transcript evidence of this section.

### Name Lines In The Summary

Evidence that names a line:
- Direct address answered in the next turn: "<name>, the problem is X" names the speaker as someone other than <name>, and the earlier point as that person's.
- A reply by name: "replying to what <name> said about X" names the line it answers as that person's.
- Self-identification or a question addressed by name and answered: "back to you, Michel" after "can I finish this this week?".

Never evidence: the label number, the order people first speak, the calendar roster, the same label in another meeting, or a guess at a voice. One label often carries several voices, so name lines, not labels: write the name on the points the evidence ties to that person and leave the rest unnamed.

In the summary, add one sentence under Meeting Summary saying names come from the transcript and unproven lines stay unnamed. The Brand Integration meeting (id 141) on 2026-12-01 is the worked example in the history file.

### Name Speakers In Past Meetings

For "name the speakers in my past meetings". The commands, their output and the safety rules are in [`cli-capabilities.md`](./cli-capabilities.md) §3 and §5. A voice match is a suggestion, and the operator decides every name. Until the operator settles open item 2 in [`history-and-open-items.md`](./history-and-open-items.md), a write follows the `AGENTS.md` boundary: Muesli is closed and a dated backup exists.

1. **Check the build.** `muesli-cli speakers --help` must list the commands. Without them the fork build with `cli-speaker-assignment` is not installed: say so and stop.
2. **List people.** `muesli-cli speakers people --query <first letters>` gives each person's `personID` and `voiceSamples`. A person with no voice sample cannot be suggested, so name one or two of their labels by hand first.
3. **Show a meeting.** `muesli-cli speakers show ID` lists its labels with line counts, the applied name and the suggestions with their confidence. A label with no suggestion and transcript evidence from this section is named with `speakers assign ID --label L --person P`, after `--dry-run` and on the operator's yes. When the person is not in Muesli yet, `speakers people --query` finds nobody and the assign exits 3. Then, on the operator's yes for adding that person, add `--create`: the dry run shows the name in `createdPerson` and makes nobody, and the real run adds the person to the meeting's people and names the label. `--create` uses a person who already has the name, refuses a name several people share and never takes an address or a phone number. Keep its printed `undo`, which also deletes the person when nothing else uses them. An open meeting in the app may list the new person among its people only after it is opened again. Adding the person, and removing them with the undo, resets an automatic chat title that cites the meeting to "New chat" and drops a rolling summary that draws on it, as the app's **Add person** does, so say so when the operator has chats about that meeting. A create refused because a person of that name was added meanwhile wrote nothing: run it again, and it names the label after that person.
4. **Count the review.** `muesli-cli speakers review run --dry-run --limit N` counts the meetings that hold no voice sample and the seconds of audio it would listen to, and writes nothing. It is refused when voice memory is off in Muesli's settings, and turning it on is the operator's. Report the counts and ask the operator for a yes. Leave out `--limit` only when the operator wants every meeting.
5. **Run the review.** `muesli-cli speakers review run --limit N` listens to each kept recording, prints one progress line per meeting and stores suggestions as one batch. It names nothing. Keep the `batchID`, which starts with `review-`, and the printed `undo`, which already carries any `--db-path` or `--support-dir` the run was given. A run that stored nothing prints both as `null` with an `undoNote`, and exit 130 after Ctrl-C means nothing was kept. A failure that names `review undo BATCH` or `review show BATCH` in its fix means rows of the run may remain: show the operator that fix before anything else. A cancelled run and a run stopped by a store failure tell the running app to read again.
6. **Show the batch.** `muesli-cli speakers review show BATCH` lists every suggestion with its meeting, label, name, score and confidence. Present it grouped by meeting, `high` first, with the line count of each label from `speakers show ID`.
7. **Decide per label or per batch.** For one label, `speakers accept ID --label L` or `speakers reject ID --label L`, with `--person P` when a label holds several suggestions. For the whole batch, `speakers review accept BATCH` or `speakers review reject BATCH`. Every decision runs with `--dry-run` first, then for real on the operator's yes for that change. Show the dry run's `undo` with it: when it is `null`, read its `undoNote` to the operator, since that is what the write cannot take back. Accepting a suggestion is such a write. A decision refused because the label was named meanwhile, or a batch row `skipped: the label was named meanwhile`, `skipped: the suggestion changed` or `skipped: already named`, means the label changed under you: run `speakers show ID` again and ask again. A batch decision that stopped on a store failure partway says how many it decided and names `review show BATCH` and `review undo BATCH`: report the count and ask before either.
8. **Undo when wanted.** When a label write printed an `undo` command, run that line, which restores the label exactly. The undo of a create carries `--remove-person`. When something else uses the person by then, such as another label, it still takes the label back but keeps the person, with `removedPerson: null` and a `meta.warnings` entry that says why: report that to the operator, and ask before clearing that use to delete the person. Pass `--remove-person` only as a printed undo hands it over, since it deletes a person and has no undo of its own. When `undo` was `null`, nothing restores it exactly: `speakers clear` takes a name back without the suggestion it came from, and a rejection is cleared by `speakers assign` to the same person, or by `speakers rename` when the label holds another name. `review accept` and `review reject` print `review undo BATCH` only when they changed something, and that command removes the whole review rather than restoring the suggestions. `speakers review undo BATCH` removes the whole batch, its names and the rejections made on its labels since it began, including a later rejection of the operator's on those labels. It has no undo, so dry-run it and say what it would remove first.
9. **Read back and record.** Run `speakers show ID` for each meeting that changed and compare it with the dry run. Record a dated line in the history file with the batch id and the counts, never the names.

---

## 6. SUMMARY REVIEW

1. Read `formattedNotes` and the transcript. Check each decision and action item against a line in the transcript; search the transcript for the key words of each.
2. Fix only what the transcript proves: names and spellings per the vocabulary, owners per §5, a decision that no line supports marked as unconfirmed. Keep the template's `## ` sections and their order.
3. Save the original, write with `muesli-cli meetings update-notes ID --file NEW.md`, then read `formattedNotes` back and compare it with `NEW.md`. Confirm `rawTranscript` is unchanged.
4. Run `bash scripts/status.sh` and record the change.

When the same weakness shows up in several meetings, such as owners never named, propose a change to the template prompt instead of fixing summaries one by one. The template procedure is [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) §3, and the operator approves it.

Rollback for any summary edit: `muesli-cli meetings update-notes ID --file "$HOME/Library/Application Support/Muesli/notes-backup-ID-YYYY-MM-DD.md"`.
