---
title: "App context for dictation"
description: "App context for dictation reads the frontmost app, the text before the cursor and the selected text and adds them to the cleanup prompt for a dictation."
trigger_phrases:
  - "app context for dictation"
  - "app context"
  - "screen ocr context for dictation"
  - "text before the cursor"
version: 1.0.0.0
---

# App context for dictation

## 1. OVERVIEW

App context for dictation reads the frontmost app, the text before the cursor and the selected text and adds them to the cleanup prompt for a dictation.

The user meets it in Settings as the "App context" row and, one step further, as the "Screen OCR context for dictation" row.

---

## 2. HOW IT WORKS

"App context" writes `enableScreenContext`. The row needs Accessibility and reports "Grant Accessibility in System Settings to enable app context." when `AXIsProcessTrusted()` is false. Turning it on calls `requestScreenContextEnable`, and turning it off also clears `enableDictationOCRContext`. "Screen OCR context for dictation" writes `enableDictationOCRContext` and reports "Enable app context first." until app context is on. It also needs Screen Recording, checked with `CGPreflightScreenCaptureAccess`.

`capture` in `DictationContextCapture` reads the frontmost application from `NSWorkspace.shared.frontmostApplication` and fills a `DictationContext`. With Accessibility it reads up to `maxDocumentChars` characters before the cursor through `kAXStringForRangeParameterizedAttribute`, reads the selected text and, for a browser, the document URL. The document identifier comes from the document attribute or from the window title. `formatForPrompt` turns the result into the block the post-processor reads, starting with "App: " and adding the document context, the selected text and the OCR text when each is present. `formatForStorage` writes the compact value for the `app_context` column.

When OCR is on and Screen Recording is granted, `capture` calls `captureVisibleScreen` in `ScreenContextCapture` and keeps the OCR text only when the bundle identifier matches the Accessibility capture. When that capture holds a document identifier, it must match too. `ScreenContextCapture` binds the focused window by frame and title, refuses an ambiguous match, captures that window and runs on-device OCR. The screenshot is not saved and only the recognized text is used.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/screen-context-capture.swift` | Shared | line 474: ScreenContextCapture binds the focused window and turns it into recognized text |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `app_context` and `ocr_context` rows write the two config values and request the enable flow |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the prompt text that `DictationContextCapture.formatForPrompt` builds |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/app-context.md`
- Origin: upstream

Related references:
- [dictation-paste.md](dictation-paste.md) - Insert dictated text
- [dictations-history.md](dictations-history.md) - Dictations history
