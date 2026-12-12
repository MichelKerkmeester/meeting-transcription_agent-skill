---
title: "Re-summarize a meeting"
description: "Re-summarize sends a saved meeting through the summary backend again and replaces its generated notes."
trigger_phrases:
  - "re-summarize a meeting"
  - "re-summarize"
  - "regenerate meeting notes"
  - "apply meeting template"
version: 1.0.0.0
---

# Re-summarize a meeting

## 1. OVERVIEW

Re-summarize sends a saved meeting through the summary backend again and replaces its generated notes.

In this fork, a re-summarize keeps a stored template prompt when the stored template name is missing. A user runs it from the "Re-summarize" action on a saved meeting or from the "Re-summarize Notes?" alert after a transcript edit.

---

## 2. HOW IT WORKS

A user opens a saved meeting and presses Command-R for "Regenerate notes", or picks a provider and model under "Regenerate with…" in the Command-K panel. The app resolves the template snapshot stored with the meeting and sends the transcript and template prompt to the selected summary backend. The transcript goes through `SpeakerNameSummaryInput.transcript`, so the notes read the speaker names the meeting shows now. The generated title reads the same named transcript. On success the new notes replace the previous generated notes on the same meeting. A pending template change shows "Apply template" and runs the same flow with the selected template. The "Re-summarize Notes?" alert offers the same action after a transcript edit when the backend is configured.

The snapshot keeps the stored template ID, name, kind and prompt. When the stored name is missing but the stored ID and prompt are present, the app keeps the stored prompt and fills the name from the template list or uses "Saved template". When the meeting has no stored snapshot, the app resolves the stored template ID against the current templates and falls back to the configured default template or Auto.

The app checks the backend before it starts. When the backend is not configured, the completion receives `MeetingSummaryError.notConfigured` and the saved notes stay. `runMeetingResummary` keeps overlapping requests counted until the last one settles. When the title is empty or "Meeting" and the meeting has no calendar event, the app also asks for a title and saves it unless a rename is pending.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 6986: resummarize resolves the template snapshot and regenerates the meeting notes |
| `native/muesli-native/sources/muesli-native-app/speaker-name-summary-input.swift` | Shared | line 13: transcript of `SpeakerNameSummaryInput` reads a saved meeting's speaker names and names the transcript it sends |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Builds the summary and title requests for the selected backend |
| `native/muesli-native/sources/muesli-core/meeting-templates.swift` | Shared | `MeetingTemplates.snapshot` builds the snapshot from the stored meeting values |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | Provides the "Re-summarize" action and the "Re-summarize Notes?" alert |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks that missing backends and a Claude Code failure leave saved notes unchanged |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the `MeetingResummarizationPolicy` title rules |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/resummarize.md`
- Origin: fork-changed (template-transfer-and-snapshot-fallback)

Related references:
- [meeting-templates.md](meeting-templates.md) - Meeting note templates
- [meeting-summary.md](meeting-summary.md) - Meeting notes by a model
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - Where speaker names reach the notes and other outputs
