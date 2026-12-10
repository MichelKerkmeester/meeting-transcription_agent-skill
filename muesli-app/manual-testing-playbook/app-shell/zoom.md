---
title: "MUE-263 -- Main window zoom"
description: "This scenario checks Main window zoom for MUE-263: the View menu zooms the main window from 67 to 200 percent without disturbing a recording, an input method composition, the notes undo stack or the layout at the window minimum."
version: 1.0.0.0
---

# MUE-263 -- Main window zoom

---

## 1. OVERVIEW

This scenario checks the browser-style zoom of the main window on a real Mac: a zoom during a live recording, a zoom while an input method composes, undo in the notes editor after a zoom, the shortcuts on a US and on a non-US keyboard layout, and the layout at 200 percent with the window at its minimum. The automated tests cover the ladder, the menu and the sizes, but they cannot hear a recording, drive an input method or judge what a zoomed page looks like.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open, and setup is finished, so the dashboard opens in place of the setup window.
- Microphone and System Audio access are granted for muesli, shown under **Settings**, **General**, **Permissions**.
- A meeting transcription model is ready under **Models**.
- Open the **View** menu and note the **Zoom Level** line, so that Undo can return to it.
- Under **System Settings**, **Keyboard**, **Text Input**, the input sources hold the US layout, one non-US layout such as German, and Japanese Romaji. Note which of them you added for this run.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-263
- Feature Name: Main window zoom
- Scenario Objective: A zoom scales the main window and nothing else, keeps a running recording, an input method composition and the notes undo stack intact, answers its shortcuts on both layouts and leaves a usable page at 200 percent at the window minimum.
- Exact Prompt: `I want to make the muesli window larger and smaller like a web page, also while a meeting records.`

### Exact Command Sequence

1. Choose **View**, **Actual Size**, then open the **View** menu and read the zoom items.
2. Open the menu bar icon and choose **Start Meeting Recording**. Start reading the fixture script aloud and keep reading through steps 3 and 4.
3. While you read, press Command-= three times, then Command-minus twice, with the meeting window in front.
4. Open the menu bar icon and look at its menu, then look at the notch pill or the floating indicator.
5. Finish the script and click **Stop** in the meeting header. Open the new meeting and click **Transcript**.
6. Click the notes of the fixture meeting and type `Velmoor` on a new line.
7. Press Command-=, then press Command-Z.
8. Switch the input source to Japanese Romaji, click the notes, type `nihon` so the text shows underlined, and press Command-= before you confirm it. Then press Return to confirm it.
9. Switch to the US layout. Press Command-0, Command-=, Command-Shift-= and Command-minus, and read **View**, **Zoom Level** after each.
10. Switch to the non-US layout. Press Command-0, then Command with the key that types `+`, then Command with the key that types `-`, and read **View**, **Zoom Level** after each.
11. Press Command-= until **Zoom In** is greyed in the **View** menu. Then drag the window's corner to make it as small as it goes.
12. Quit muesli from the menu bar menu, open it again and open the **View** menu.

### Expected Signals

- Step 1: the **View** menu shows **Zoom In** with Command-+, **Zoom Out** with Command-minus and **Actual Size** with Command-0, and a greyed line **Zoom Level: 100%**. **Actual Size** is greyed.
- Step 3: the page text, icons and spacing grow and shrink with each press, the meeting timer keeps counting without a pause or a jump, and the recording stays on.
- Step 4: the menu bar menu, the notch pill or the floating indicator, and the floating transcript panel when it is shown, keep their size.
- Step 5: the transcript holds the lines read during the zoom presses, with no missing passage around them.
- Step 7: the page grows, and Command-Z removes the typed `Velmoor` and leaves the text at the new size.
- Step 8: the underlined composition stays underlined and keeps its candidate after Command-=. After Return the confirmed text sits in the notes at the new size.
- Step 9: Command-0 shows **Zoom Level: 100%**, Command-= shows 110%, Command-Shift-= shows 125% and Command-minus shows 110%.
- Step 10: Command-0 shows 100%, the `+` key shows 110% and the `-` key shows 100%.
- Step 11: **Zoom Level: 200%** shows and **Zoom In** is greyed. The window stops at a minimum that fits on the screen, and no text overlaps, no label is cut off and the sidebar, the page title and the page controls stay readable and reachable.
- Step 12: the **View** menu shows **Zoom Level: 200%** again and the page opens at that size.

### Evidence

The verdict, one line of reason and which non-US layout was used. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every expected signal shows: the recording and its timer run through the zoom with no gap in the transcript, the exempt surfaces keep their size, the composition and the undo survive a zoom, the shortcuts work on both layouts, the 200 percent page is usable at the window minimum and the level returns after a relaunch.
- FAIL when the timer stalls or the transcript misses the lines read during the zoom, the menu bar menu or the notch pill changes size, a zoom breaks the composition or Command-Z undoes something else, a shortcut does nothing on one layout, the 200 percent page clips or overlaps at the minimum, or the level resets after a relaunch.

### Failure Triage

1. Click the muesli window once so it is frontmost, because the zoom shortcuts act through the menu of the frontmost app.
2. Read **View**, **Zoom Level**, because a shortcut at an end of the ladder does nothing on purpose.
3. On the non-US layout, open the **View** menu and read the shortcut it shows, because macOS may map Command-+ to another key there.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no non-US layout can be added on this Mac.
- Undo: choose the zoom level you noted with **View**, **Zoom In**, **Zoom Out** or **Actual Size**, remove the input sources you added for this run, and delete the fixture meeting in **Meetings**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/zoom.md`](../../feature-catalog/app-shell/zoom.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-263
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/zoom.md`
