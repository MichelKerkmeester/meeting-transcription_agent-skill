---
title: "MUE-164 -- Keep suggestions quiet in apps"
description: "This scenario checks Keep suggestions quiet in apps for MUE-164: an app added to the quiet list gets no ghost text and gets it back when it is removed."
version: 1.0.0.0
---

# MUE-164 -- Keep suggestions quiet in apps

---

## 1. OVERVIEW

Cotypist can stay quiet in apps you name. This scenario checks that a suggestion appears in TextEdit, stops while TextEdit is on the quiet list and returns when the chip is removed. The list is the only way to keep the ghost out of one app without turning the feature off everywhere.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open in a build that includes Cotypist.
- **Typeahead suggestions** is on.
- **Quiet in these apps** is empty and shows **On in every app**.
- TextEdit is open with an empty document.
- The **Privacy** switch in the **Timeline** filter bar is off.

- Feature ID: MUE-164
- Feature Name: Keep suggestions quiet in apps
- Scenario Objective: An app on the quiet list gets no suggestion and gets suggestions again once its chip is removed.
- Exact Prompt: `I want to stop the suggestions in one app and get them back when I remove that app from the list.`

### Exact Command Sequence

1. Open Muesli, click **Settings** in the sidebar, choose **Experimental** and scroll to the **Cotypist** section.
2. Read the **Quiet in these apps** row and the empty state under it.
3. Switch to TextEdit, click in the document and type `The lanterns hang on the ` with a space at the end.
4. Switch back to Muesli, click **Add app** and choose TextEdit in the **Open apps** section.
5. Read the **Quiet in these apps** row again.
6. Switch to TextEdit, press Return, type `The north path has ` with a space at the end and wait.
7. Switch back to Muesli and click the small remove button inside the TextEdit chip.
8. Switch to TextEdit, press Return, type `I will send the supplier the ` with a space at the end and wait.

### Expected Signals

- Step 2: the **On in every app** empty state shows and no chip is in the list.
- Step 3: grey text appears after the caret a moment after the space.
- Step 4: the menu lists an **Open apps** section with TextEdit in it.
- Step 5: a chip named TextEdit shows in the list and **On in every app** is gone.
- Step 6: no grey text appears, however long you wait.
- Step 7: the chip is gone and **On in every app** shows again.
- Step 8: grey text appears after the caret again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no grey text shows in TextEdit while its chip is on the list and grey text returns once the chip is removed.
- FAIL when grey text still shows in TextEdit while its chip is on the list or the chip does not appear or no grey text returns after the chip is removed.

### Failure Triage

1. Check that the TextEdit chip is still in **Quiet in these apps**.
2. Check that **Typeahead suggestions** is on and that the **Privacy** switch in **Timeline** is off.
3. Type one more word that ends with a space in TextEdit and wait two seconds.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example **Typeahead suggestions** is off, so the section shows only the switch and no quiet list.
- Undo: click the remove button on the TextEdit chip if it is still there, then delete the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`typing-suggestions/cotypist-quiet-apps.md`](../../feature-catalog/typing-suggestions/cotypist-quiet-apps.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Typing suggestions
- Playbook ID: MUE-164
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `typing-suggestions/cotypist-quiet-apps.md`
