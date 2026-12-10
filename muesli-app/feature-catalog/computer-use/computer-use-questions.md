---
title: "Questions during a run"
description: "Questions during a run ask the user to pick or type a missing choice before the spoken command continues."
trigger_phrases:
  - "questions during a run"
  - "computer use question"
  - "muesli asks which option"
  - "answer a computer use question"
version: 1.0.0.0
---

# Questions during a run

## 1. OVERVIEW

Questions during a run ask the user to pick or type a missing choice before the spoken command continues.

A person meets the question in the floating indicator or under the notch while a spoken Muesli settings request waits for an answer.

---

## 2. HOW IT WORKS

The settings planner can choose `ask_user_question` when it needs a missing choice. `ComputerUseSettings` handles that call in its `run` method, validates the question and calls the `ask` handler. The controller sets the status "Waiting for your answer", records a trace event and passes the question to `ComputerUseQuestionPresenter`.

`ComputerUseQuestion` holds the question text and a list of options. Its `validate` method requires 2 to 4 distinct options and rejects an empty question, an empty option, fewer than 2 options, more than 4 options and duplicate options. The view shows "Your answer", one button per option, "Or type your answer", "Cancel" and "Submit". Submit stays disabled while the typed answer is empty. Cancel throws `CancellationError`.

The presenter's `ask` method suspends the tool call with a continuation. It dismisses the question before it resumes the call. A second answer is ignored. Cancellation dismisses the question once. The floating indicator reuses its window for the question and restores the earlier position when the question closes. The notch shows the same view with a collapse control.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-question.swift` | Handler | line 52: ComputerUseQuestionPresenter suspends a tool call until the user answers or cancels. |
| `native/muesli-native/sources/muesli-native-app/computer-use-settings.swift` | Handler | Handles the ask_user_question call and waits for the answer. |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Sets the waiting status and presents the question through the indicator. |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | Renders the question in the floating pill and restores its earlier position. |
| `native/muesli-native/sources/muesli-native-app/notch-indicator-controller.swift` | Handler | Renders the question under the notch with a collapse control. |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks that a question answers once, dismisses once and cancels when the run stops. |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-questions.md`
- Origin: upstream

Related references:
- [computer-use-settings.md](computer-use-settings.md) - The settings requests that can ask a question.
- [computer-use-agent.md](computer-use-agent.md) - The run that waits for the answer.
