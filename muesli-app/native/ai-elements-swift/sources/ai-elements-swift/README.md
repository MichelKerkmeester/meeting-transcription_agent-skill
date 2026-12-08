---
title: "ai-elements-swift Sources: AI Chat Components"
description: "SwiftUI views, icons and theme tokens that render AI chat surfaces for a host app."
trigger_phrases:
  - "ai elements swift"
  - "swiftui chat components"
  - "ai elements theme"
  - "ai tool and reasoning views"
version: 1.0.0.0
---

# ai-elements-swift Sources: AI Chat Components

---

## 1. OVERVIEW

`ai-elements-swift/` holds the SwiftUI source of the AI elements component library. Each file exports one view or one small set of value types. Views take text, selections, state values and callbacks as parameters, and they read visual tokens from the environment.

The package manifest names one target for this folder, copies `resources` as a bundle resource and adds a separate test target outside this folder. Every view file imports `SwiftUI`. `ai-markdown-block.swift` imports `Foundation` and holds the markdown parser.

---

## 2. DIRECTORY TREE

```text
ai-elements-swift/
+-- ai-elements-theme.swift      # Tokens and the theme environment
+-- ai-icon.swift                # Icon names and Lucide vectors
+-- ai-message.swift             # Message layout by role
+-- ai-disclosure.swift          # Disclosure view and style
+-- ai-tool.swift                # Tool card and state indicator
+-- ai-activity-row.swift        # Activity row by state
+-- ai-reasoning.swift           # Reasoning summary disclosure
+-- ai-shimmer.swift             # Status label with a highlight sweep
+-- ai-response.swift            # Markdown response rendering
+-- ai-markdown-block.swift      # Block parser
+-- ai-source-passage.swift      # Citation passage row
+-- ai-attachment.swift          # Removable attachment chip
+-- ai-attachment-preview.swift  # Attachment preview card
+-- ai-prompt-input.swift        # Prompt composition surface
+-- ai-model-selector.swift      # Model choice list
+-- ai-thinking-slider.swift     # Thinking level slider
+-- ai-elements-showcase.swift   # Debug previews
+-- resources/                   # NOTICE and license texts
`-- README.md
```

---

## 3. KEY FILES

| File | Responsibility |
|---|---|
| `ai-elements-theme.swift` | Holds the `AIElementsTheme` tokens, the `aiElementsTheme` environment value and the `aiElementsTheme` view modifier. |
| `ai-icon.swift` | Defines `AIIconName`, the `AIIcon` view and `LucideShape`, which draws a path for each name. |
| `ai-message.swift` | Defines `AIMessageRole` and `AIMessage`, which aligns host content by role. |
| `ai-disclosure.swift` | Defines `AIDisclosure` and `AIElementsDisclosureStyle`, the shared expand control. |
| `ai-tool.swift` | Defines `AIToolState`, `AIExecutionIndicator` and the `AITool` card with input, output and error sections. |
| `ai-activity-row.swift` | Defines `AIActivityState` and `AIActivityRow`, a title with an optional detail and a state indicator. |
| `ai-reasoning.swift` | Defines `AIReasoningState` and `AIReasoning`, which shows a supplied summary behind a disclosure. |
| `ai-shimmer.swift` | Defines `AIShimmer`, a status label with a highlight sweep. The sweep is left out when Reduce Motion is on. |
| `ai-response.swift` | Defines `AIResponse`, which renders headings, lists, quotes, code blocks and tables. |
| `ai-markdown-block.swift` | Defines `AIMarkdownBlock` and its `parse` function for lines, fenced code and tables. |
| `ai-source-passage.swift` | Defines `AISourcePassage`, a row with a number, metadata, a preview and an action. |
| `ai-attachment.swift` | Defines `AIAttachment`, a chip with an icon, a title and a remove button. |
| `ai-attachment-preview.swift` | Defines `AIAttachmentPreview`, a card with an optional `Image` preview and a remove button. |
| `ai-prompt-input.swift` | Defines `AIPromptInput`, which stacks a header, an editor and a footer in one surface. |
| `ai-model-selector.swift` | Defines `AIModelChoice` and `AIModelSelector`, a row list driven by host choices. |
| `ai-thinking-slider.swift` | Defines `AIThinkingChoice`, `AIThinkingSlider`, `AIThinkingDragState` and `AIThinkingScale`. |
| `ai-elements-showcase.swift` | Holds `#Preview` blocks under `#if DEBUG` and declares no types. |
| `resources/` | Holds `NOTICE` and the `licenses` folder with the bundled license texts. |

---

## 4. BOUNDARIES AND FLOW

| Boundary | Rule |
|---|---|
| Imports | Each view file imports `SwiftUI`. `ai-markdown-block.swift` imports `Foundation` only. |
| Public surface | Types marked `public` form the surface. `LucideShape`, `AIElementsDisclosureStyle`, `AIExecutionIndicator`, `AIThinkingDragState` and `AIThinkingScale` stay internal. |
| State | Hosts pass text, selections, execution state and callbacks. The views keep local expansion and drag state only. |

`AIResponse` parses its markdown string into `AIMarkdownBlock` values. `AIReasoning` reuses `AIResponse` for the summary text and `AIShimmer` while the state is not completed. `AITool` and `AIActivityRow` share `AIExecutionIndicator`. `AIDisclosure`, `AITool` and `AIReasoning` share `AIElementsDisclosureStyle`.

```text
AIMarkdownBlock.parse      ◀── AIResponse
AIResponse                 ◀── AIReasoning
AIShimmer                  ◀── AIReasoning
AIExecutionIndicator       ◀── AITool, AIActivityRow
AIElementsDisclosureStyle  ◀── AIDisclosure, AITool, AIReasoning
```

A host view applies the `aiElementsTheme` modifier. Each component view reads the tokens with `@Environment(\.aiElementsTheme)`.

---

## 5. VALIDATION

Run from the repository root:

```bash
bash scripts/fork.sh build
```

The last output line starts with `ok`. Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 6. RELATED

- [ai-elements-swift package README](../../README.md)
- [ARCHITECTURE.md](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
