# Muesli Meetings User Guide

> Ask Claude in this folder and it handles the work. This guide covers the steps you take in Muesli yourself.

---

## 1. OVERVIEW

Everything lives on this Mac. Type each command on one line in the Terminal, from this folder.

| What | Where |
|---|---|
| The app | Muesli, in the menu bar and `/Applications` |
| Your meetings, notes and audio | `~/Library/Application Support/Muesli/` (never edit by hand) |
| Your templates | Muesli's meeting templates: **Barter Meeting** (default) and **Barter Daily** |
| Your vocabulary | Muesli's Dictionary tab: 35 names and terms |

---

## 2. THE EASIEST WAY: ASK CLAUDE

Open Claude Code in this folder (`AI Systems/AI Systems/Muesli Meeting Transcriptions`) and say what you want: "daily recap", "weekly recap", "what's open for me", "file my new meetings", "status" or "send the to-do list". To improve things: "label the speakers in today's meeting", "check the notes of <meeting>", "which transcription model is best", "review my vocabulary" or "review my folder structure".

When Claude needs Muesli closed for a change, it quits and relaunches the app itself and tells you. Don't record a meeting during that minute.

---

## 3. YOUR OWN STEPS IN MUESLI

1. **Pick the template for a meeting**: open the meeting, press Command T and choose a template, then press Command R to write the notes with it. **Barter Daily** suits the dailies, **Barter Meeting** everything else.
2. **Play the audio**: open a meeting and its recording plays in the bar under the title; Space plays and pauses.
3. **Re-transcribe**: open the meeting, press Command K and choose Re-transcribe. It replaces the transcript and regenerates the summary from the audio (your written notes are kept), so only do it when the old transcript is poor.
4. **Folders**: create, rename and nest folders in the sidebar. Tell Claude when you add a folder that needs its own filing rule.
5. **Add a word Muesli mishears**: Dictionary tab, add the word and, if needed, what it is misheard as. Tell Claude so the snapshot stays current. Muesli applies these words to dictation, not to meeting transcripts yet, so Claude fixes names in a meeting's notes instead.
6. **Work the meeting list from the keyboard**: on the Meetings page type in the search field at the top to narrow the list, and pick a folder or People in the menu right of it. The Today band above the list shows today's meetings, the one recording and the calendar events still to come. Up and down move the selection, Return opens the meeting or joins the event, and Escape on a meeting goes back. Command K lists what you can do with the selection (rename, move to a folder with Command Shift M, delete) and the import and template commands. Command N starts a new meeting and Command J opens the chat box as a panel over the bottom bar; Escape closes it and keeps what you typed. A folder shows the Today band too when it holds a meeting of today.
7. **Work a meeting from the keyboard**: an open meeting has a slim header and the same bottom bar. Return copies what the page shows (the notes or the transcript), Option Command 1 and Option Command 2 switch between them, and Escape goes back. Command K lists every action with its key: Resume recording (Command Shift R), Export (Command E), Regenerate notes (Command R), Change template (Command T), Move to folder (Command Shift M), Edit people (Command Shift P), play or pause the recording (Option Command P) and Delete (Control X). During a recording Stop stays on the page and Command Shift M marks the moment in your notes.
8. **Work the Timeline and Dictations from the keyboard**: both pages are one-line lists under a search field, with your streak, words, WPM and meetings as a gray line under it (click a figure for Insights). Up and down move the selection and Return copies the text, or opens a meeting or a Vidshot. Command Return pastes the text into the app you were in before Muesli, Command Y shows the whole text under the row and Control X deletes it after a check. Command K lists every action, Command J asks a question and Escape clears the search. The app formatting and iPhone sync invitations sit in the bottom bar until you close them.
9. **Search everything and move around from the keyboard**: Command F (or the Search row at the top of the sidebar) opens search across your dictations, meetings, chats and screen history. Pick All, one kind or People in the menu right of the field. Results are one line each: up and down move the selection, Return opens it and Command K lists the actions, including the scope and date range. The sidebar groups its pages under Library, Capture and App; hold the pointer over a page to see its key. Command 1 opens Dictations, Command 2 Meetings, Command 3 Timeline, Command 4 Time Turner, Command 5 Vidshots, Command 6 People, Command 7 Chat, Command 8 Dictionary and Command 9 Models. A page can be moved up or down within its own group.
10. **Zoom the window**: Command = (or Command Shift =) zooms in, Command - zooms out and Command 0 returns to actual size, from the View menu too. Muesli remembers the level.

---

## 4. YOUR FILING RULES

| Meeting | Folder |
|---|---|
| Communities | Communities |
| The strategy person took part (except Communities). The name is set in your `local-settings.json` | Product Strategy |
| Daily - Direction switch / Side quest team / Product | Daily, in the matching subfolder |
| Strategy syncs, product priorities, WBR | Product Strategy |
| Design and brand check-ins | Design Check-in |
| Company-wide sessions | Barter |
| Kick-offs | Kick-offs |
| Everything else | Random |

Say a new rule to Claude ("from now on, X goes to Y") and it is added.

---

## 5. WHAT RUNS BY ITSELF

| When | What |
|---|---|
| A calendar meeting starts | Muesli records it (auto-record on) and stops when it ends |
| A Slack call starts (desktop app or browser huddle) | Muesli records it without a click and stops when the call ends. Stopping it by hand keeps it stopped for that call |
| A recording ends | Muesli transcribes it and writes notes with Barter Meeting, through Claude Code |
| Right after that | The filing hook puts the meeting in its folder when a rule clearly decides it. The rest stay unfiled until you say "file my new meetings" |
| Right after that | Muesli saves the meeting's notes as a Markdown file in `meeting-notes/` in this folder, and the hook moves it into the subfolder that matches the meeting's folder in Muesli, such as `meeting-notes/Dailies/D. Product/`. Unfiled meetings stay at the top |

Nothing else runs on a schedule: recaps happen when you ask. To see what the hook decided, read the last lines of `meeting-hook-filing.jsonl` in Muesli's data folder.

**A new Muesli release.** The app never updates itself. `bash scripts/fork.sh status` says when upstream has a newer release, and `bash scripts/fork.sh repin latest` takes it into the source, as section 4 of `muesli-app/fork/README.md` describes. Ask Claude to do it.

**Testing the app by hand.** `muesli-app/manual-testing-playbook/manual-testing-playbook.md` holds one scenario per feature. Read its run rules and fixtures first. Then open one scenario, check its preconditions, follow its steps in Muesli and finish with its undo line. Note `PASS`, `FAIL` or `SKIP` with one line of reason in `benchmark/reports/<date>--muesli-app--<variant>/verdicts.csv` in this folder, with no meeting text and no names.

**Testing the agent by hand.** `manual-testing-playbook/conversations/` holds scripted chats with Claude in this folder.
Read the conversation run rules in `manual-testing-playbook/manual-testing-playbook.md`, then start each chat with `claude --permission-mode manual` and deny every change to the library and anything that sends data out.
Record the id, the verdict and one line of reason as those rules say, never the reply.

---

## 6. IF SOMETHING LOOKS WRONG

Run `bash scripts/status.sh` and read the `FAIL` lines, or ask Claude "status". Every change Claude makes leaves a dated backup in Muesli's data folder, so it can be undone.
