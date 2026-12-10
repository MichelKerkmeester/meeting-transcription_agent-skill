---
title: "Quill assistant window"
description: "The Quill assistant window shows the answer below the notch with the spoken question, a Copy button and a Follow up button."
trigger_phrases:
  - "quill assistant window"
  - "quill answer"
  - "quill follow up"
  - "quill new conversation"
version: 1.0.0.0
---

# Quill assistant window

## 1. OVERVIEW

The Quill assistant window shows the answer below the notch with the spoken question, a Copy button and a Follow up button.

The user meets it after a Quill turn ends with an answer or a report about the paste. The window stays until the user starts a new conversation or dismisses the answer, or until the notch shows another state.

---

## 2. HOW IT WORKS

### The answer panel

`completeQuillAssistant` adds the turn to `QuillAssistantConversation`, writes the history entry and calls `showQuillAnswer` with the response and the question. The notch opens a panel titled "Quill" with the detail "Response" and hosts `QuillAssistantView` beneath the notch.

`QuillAssistantView` scrolls `QuillAssistantContent`. That content shows the question as a caption when it is not empty and renders the answer through `AIResponse` with text selection enabled. `QuillAssistantLayout` measures the content in a hosting view. `height` keeps the panel between a minimum height and the maximum that the notch passes in.

### Actions

"Copy" writes the answer to the pasteboard and switches its label to "Copied" until the answer changes. "Follow up" starts another Quill turn through `startToggleMode`. The pen button, labelled "New conversation", hides the panel, resets the conversation and clears the preview.

When a paste does not finish, `finishQuilTask` puts the message above the generated text, so the panel shows both.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/quill-assistant-view.swift` | Handler | line 53: QuillAssistantView draws the answer, the question and the footer buttons |
| `native/muesli-native/sources/muesli-native-app/notch-indicator-controller.swift` | Handler | `showQuillAnswer` opens the panel and hosts the view beneath the notch |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `completeQuillAssistant` supplies the answer, the question and the dismiss action |
| `native/muesli-native/sources/muesli-native-app/quill-assistant.swift` | Shared | Holds the conversation turns and the reply action |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | `FloatingIndicatorController` forwards the answer to the notch panel |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/notch-indicator-tests.swift` | Automated test | Builds `QuillAssistantView` and checks the heights from `QuillAssistantLayout` |
| `native/muesli-native/tests/muesli-tests/quill-assistant-tests.swift` | Automated test | Checks `QuillAssistantConversation` and the Quill request and client |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/quill-assistant.md`
- Origin: upstream

Related references:
- [quill-rewrite.md](quill-rewrite.md) - Quill rewrites selected text
- [quill-instruction-preview.md](quill-instruction-preview.md) - Quill instruction preview
