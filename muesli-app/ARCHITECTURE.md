---
title: "Architecture: Muesli app"
description: "How the Muesli macOS app works as one system: two Swift packages, the dependency direction between their targets, the dictation and meeting flows, the runtime subsystems and the build and test gate."
trigger_phrases:
  - "muesli architecture"
  - "swift package topology"
  - "dictation and meeting flow"
  - "build and test gate"
importance_tier: "important"
version: 1.0.0.0
---

# Architecture: Muesli app

> How the Muesli code works as one system, from the package targets to the flows that write a dictation row or a saved meeting.

---

## 1. OVERVIEW

Muesli is a native macOS app for dictation and meeting transcription. Its code lives in two Swift packages under `native/`: `native/muesli-native` and `native/ai-elements-swift`. The process starts in `native/muesli-native/sources/muesli-native-app-shell/main.swift`, where the `MuesliMain` enum calls `MuesliAppEntry.run()`. That call in `native/muesli-native/sources/muesli-native-app/app-entry.swift` creates `NSApplication`, installs `AppDelegate` and enters `NSApplicationMain`. `AppDelegate.applicationDidFinishLaunching` resolves `RuntimePaths`, registers the bundled fonts, builds a `MuesliController` and calls `start()` on it.

`native/muesli-native/Package.swift` declares four products. The library `MuesliCore` builds the `MuesliCore` target. The library `MuesliNativeAppCore` builds the `MuesliNativeApp` target, which holds the app itself. The executable `MuesliNativeApp` builds the thin shell target `MuesliNativeAppShell`. The executable `muesli-cli` builds the `MuesliCLI` target. `native/ai-elements-swift/Package.swift` declares one product, the library `AIElementsSwift`, which holds the chat views the app reuses. `MuesliController` owns the services. `AppState` holds the observable state that the windows read.

### Architecture diagram

```text
hotkey      menu bar      Shortcuts and Siri
                      │
                      ▼
┌────────────────────────────────────────────┐
│ MuesliNativeAppShell                       │
│ main.swift, app-intents/                   │
└────────────────────────────────────────────┘
                      ▼
┌────────────────────────────────────────────┐
│ MuesliNativeApp                            │
│ MuesliController, views, speech engines    │
└────────────────────────────────────────────┘
                      ▼
┌────────────────────────────────────────────┐
│ MuesliCore                                 │
│ DictationStore, meeting chat, search       │
└────────────────────────────────────────────┘
                      ▼
┌────────────────────────────────────────────┐
│ muesli.db and the support folder           │
└────────────────────────────────────────────┘
```

---

## 2. PACKAGE TOPOLOGY

```text
app root
├── native/                                 # two packages, one helper
│   ├── muesli-native/                      # package MuesliNative
│   │   ├── sources/
│   │   │   ├── muesli-core/                # stores and records
│   │   │   ├── muesli-native-app/          # controller, views
│   │   │   ├── muesli-native-app-shell/    # entry, intents
│   │   │   ├── muesli-cli/                 # MuesliCLI
│   │   │   ├── muesli-llm/                 # LLM wrapper
│   │   │   ├── gemma-audio-evaluation/     # audio encoder
│   │   │   ├── audio-graph-exception-bridge/ # audio guard
│   │   │   └── local-vqe-bridge/           # C loader
│   │   ├── tests/                          # two test targets
│   │   └── local-vqe/                      # model folder
│   ├── ai-elements-swift/                  # chat components
│   ├── cotypist-input-method/              # input method
│   └── muesli-xcode/                       # xcodegen spec
├── scripts/                                # build and release
├── docs/                                   # documentation
├── design-system/                          # visual reference
├── assets/                                 # images and icons
├── database-schema.md                      # schema guide
└── README.md
```

Allowed dependency direction. Every edge below is a `dependencies:` entry of one of the two manifests:

```text
MuesliNativeAppShell       ──▶ MuesliNativeApp
MuesliNativeApp            ──▶ MuesliCore
MuesliNativeApp            ──▶ MuesliLLM
MuesliNativeApp            ──▶ GemmaAudioEvaluation
MuesliNativeApp            ──▶ AudioGraphExceptionBridge
MuesliNativeApp            ──▶ LocalVQEBridge
MuesliNativeApp            ──▶ AIElementsSwift
MuesliCLI                  ──▶ MuesliCore
MuesliCLI                  ──▶ MuesliNativeApp
MuesliTests                ──▶ MuesliNativeApp
MuesliTests                ──▶ MuesliCore
MuesliTests                ──▶ MuesliCLI
MuesliTests                ──▶ MuesliLLM
MuesliTests                ──▶ GemmaAudioEvaluation
MuesliTests                ──▶ AudioGraphExceptionBridge
MuesliTests                ──▶ AudioGraphTestSupport
MuesliTests                ──▶ LocalVQEBridge
GemmaAudioEvaluationTests  ──▶ GemmaAudioEvaluation
AIElementsSwiftTests       ──▶ AIElementsSwift
```

The direction is one way. `native/muesli-native/sources/muesli-native-app-shell` depends on `native/muesli-native/sources/muesli-native-app`. `native/muesli-native/sources/muesli-native-app` depends on `native/muesli-native/sources/muesli-core`. `MuesliCore` names no target of its own package, so the store layer cannot reach a view or a controller. `MuesliCLI` sits beside the shell and also depends on the app target. The app target reaches `AIElementsSwift` as a product of the package at `native/ai-elements-swift`. That package names no package dependency. Its test target depends on its own library. Nothing there imports the app.

The app target also names products of remote packages, among them `MLX`, `MLXNN`, `MLXLLM`, `FluidAudio`, `WhisperKit`, `Sparkle`, `TelemetryDeck`, `Tokenizers` and `Atomics`. The core target names one remote product, `ZIPFoundation`.

---

## 3. CANONICAL FLOWS

**Dictation, from the hotkey or the App Intent to the pasted text.**

1. `HotkeyMonitor` in `native/muesli-native/sources/muesli-native-app/hotkey-monitor.swift` turns a key press into a call of its `onStart` or `onStop` closure.
2. `MuesliController` in `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` assigns those closures to `handleStart()` and `handleStop()`.
3. `handleStart()` calls `beginRecording(mode:duckingEnabled:mediaPauseEnabled:captureInterval:)` on `DictationAudioSessionManager` in `native/muesli-native/sources/muesli-native-app/dictation-audio-session-manager.swift` and keeps the returned session id.
4. `handleStop()` calls `stop()` on the same manager. The session then reports the `stopped` case of `DictationAudioSessionEvent` with the recorded WAV file to `handleDictationAudioSessionEvent(_:)`, which calls `finishStandardDictationStop(wavURL:startedAt:hostedSession:)`.
5. `finishStandardDictationStop(wavURL:startedAt:hostedSession:)` runs `BufferedDictationFinalizer.transcribe(session:recordedSampleCount:drainTimeout:onDecision:reuse:nonStreaming:)` from `native/muesli-native/sources/muesli-native-app/buffered-dictation-finalizer.swift` and gets a `SpeechTranscriptionResult`.
6. The same method finishes in `completeDictationPaste(text:duration:appContext:startedAt:formattingRules:backend:bodhanMeasurement:transcriptionModel:latencyTrace:recoveredAfterFailure:)`, which calls `paste(text:appendDictationSentenceSpace:prepareTextForTarget:onTextPrepared:pasteboard:)` on `PasteController` in `native/muesli-native/sources/muesli-native-app/paste-controller.swift`. That function writes the clipboard, sends the paste shortcut and the text lands at the cursor.

The App Intent enters at the same controller. `StartDictationIntent` in `native/muesli-native/sources/muesli-native-app-shell/app-intents/start-dictation-intent.swift` calls `MuesliShortcutsRuntime.waitForController(timeout:)`, then `startDictationForShortcuts()`. That method runs the admission guards and calls `handleToggleStart()`. `StopDictationIntent` reaches `stopDictationForShortcuts()`, which calls `handleToggleStop()`.

A streaming backend takes the second path. `StreamingDictationController` in `native/muesli-native/sources/muesli-native-app/streaming-dictation-controller.swift` starts with `start()`. Its partial text is typed at the cursor with `typeText(_:)` on `PasteController`. On stop, `handleStop()` calls `stop` on the streaming controller with a completion closure and `finishNemotronStreamingStop(finalText:startedAt:sessionID:)` closes the flow through `completeDictationPaste(...)`.

**A recorded meeting, from the start of the recording to the saved notes.**

1. `startMeetingRecording(...)` on `MuesliController` checks the backend and writes the live row with `createLiveMeeting(...)` on `DictationStore` in `native/muesli-native/sources/muesli-core/dictation-store.swift`.
2. `installMeetingCapture(id:title:calendarEventID:backend:templateSnapshot:)` builds the microphone recorder and a `MeetingSession` from `native/muesli-native/sources/muesli-native-app/meeting-session.swift`.
3. `MeetingSession.start()` begins capture. Rotated chunks go to `transcribeMeetingChunk(at:backend:...)` on `TranscriptionCoordinator` in `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift`. `MeetingChunkCollector` keeps the in-flight tasks.
4. `stopMeetingRecording(forSystemSuspension:preservingCalendarSwitch:)` calls `MeetingSession.stop(template:onRecordingReady:)`. That method drains the collectors and calls `summarize(transcript:meetingTitle:config:template:...)` on `MeetingSummaryClient` in `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift`.
5. The notes come back in `formattedNotes` on `MeetingSessionResult`. `persistCompletedMeetingResultAndDispatchHook(_:existingMeetingID:preparedRecordingSave:)` saves them through `persistCompletedMeetingResult(...)`. That method calls `completeLiveMeeting(...)` on `DictationStore` for a live row and `insertMeeting(...)` for a new record.
6. `persistCompletedMeetingResultAndDispatchHook(...)` then calls `dispatchCompletedMeetingHook(meetingID:completedAt:details:config:)` on the hook dispatcher. When `config.autoExportMarkdownEnabled` is set, it calls `exportIfConfigured(meeting:config:)` on `MeetingMarkdownAutoExporter` in `native/muesli-native/sources/muesli-native-app/meeting-markdown-auto-exporter.swift`.

---

## 4. RUNTIME SUBSYSTEMS

**App lifecycle and controller.** `native/muesli-native/sources/muesli-native-app/app-entry.swift` holds `MuesliAppEntry`. `native/muesli-native/sources/muesli-native-app/app-delegate.swift` holds `AppDelegate`. `MuesliController` lives in `native/muesli-native/sources/muesli-native-app/muesli-controller.swift`. `AppState` lives in `native/muesli-native/sources/muesli-native-app/app-state.swift`. `RuntimePaths.resolve()` finds bundled or development resources. `ShutdownDeadline.run(seconds:)` bounds termination.

**Dictation.** `native/muesli-native/sources/muesli-native-app/hotkey-monitor.swift` reads the hotkey. `native/muesli-native/sources/muesli-native-app/dictation-audio-session-manager.swift` owns the recording session and reports `DictationAudioSessionEvent` values. `native/muesli-native/sources/muesli-native-app/buffered-dictation-finalizer.swift` turns the capture into text and `native/muesli-native/sources/muesli-native-app/paste-controller.swift` inserts it. `native/muesli-native/sources/muesli-native-app/streaming-dictation-controller.swift` covers the streaming backend. `native/muesli-native/sources/muesli-native-app/live-dictation-text-target.swift` inserts text straight into a running app.

**Meetings.** `native/muesli-native/sources/muesli-native-app/meeting-session.swift` holds `MeetingSession` and `MeetingChunkCollector`. `native/muesli-native/sources/muesli-native-app/meeting-capture-lifecycle.swift` orders start and stop against the audio device. `MeetingSummaryClient` lives in `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift`. `native/muesli-native/sources/muesli-native-app/meeting-exporter.swift` and `native/muesli-native/sources/muesli-native-app/meeting-markdown-auto-exporter.swift` write files. `MeetingHookRunner` lives in `native/muesli-native/sources/muesli-native-app/meeting-hook-runner.swift`.

**Transcription.** `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` holds the `TranscriptionCoordinator` actor. It builds buffered dictation sessions, finalizes dictation transcripts and transcribes meeting chunks. `native/muesli-native/sources/gemma-audio-evaluation` holds the native audio encoder that the app target links.

**Storage.** `native/muesli-native/sources/muesli-core/dictation-store.swift` holds `DictationStore`, which creates the SQLite schema and reads and writes dictations, meetings and folders. `native/muesli-native/sources/muesli-core/storage-models.swift` holds the records. `native/muesli-native/sources/muesli-core/muesli-paths.swift` builds the support folder and database URLs. `database-schema.md` is the written schema guide.

**Meeting chat and retrieval.** `native/muesli-native/sources/muesli-core/meeting-chat-store.swift` holds `MeetingChatStore`, `native/muesli-native/sources/muesli-core/meeting-chat-retrieval.swift` holds the passage search and `native/muesli-native/sources/muesli-core/meeting-chat-sql.swift` holds the chat tables and triggers. `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` drives a chat turn in the app. `docs/meeting-chat-architecture.md` is the reference.

**Global search.** `native/muesli-native/sources/muesli-core/global-search-index.swift` defines `GlobalSearchQuery` and `GlobalSearchKind`. `native/muesli-native/sources/muesli-core/global-search-service.swift` merges the hits. `native/muesli-native/sources/muesli-native-app/global-search-worker.swift` and `native/muesli-native/sources/muesli-native-app/global-search-panel.swift` run and show the search.

**Model downloads and model state.** `native/muesli-native/sources/muesli-core/model-download-coordinator.swift` reports `ModelDownloadPhase` and installs downloaded files. `native/muesli-native/sources/muesli-core/managed-asr-model-downloads.swift` and `native/muesli-native/sources/muesli-core/hugging-face-model-manifest-resolver.swift` plan an ASR download. `native/muesli-native/sources/muesli-native-app/models-view.swift` renders the state.

**Settings.** `native/muesli-native/sources/muesli-native-app/muesli-setting.swift` defines `MuesliSetting` with its `Choice` and `Snapshot` types. `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` declares the catalog that the settings screen and the voice tools share. `native/muesli-native/sources/muesli-native-app/muesli-setting-control.swift` renders one setting and `native/muesli-native/sources/muesli-native-app/settings-view.swift` holds the panes.

**Computer use.** `native/muesli-native/sources/muesli-native-app/computer-use-executor.swift` defines `ComputerUseExecutionResult` with its `Status` cases. `native/muesli-native/sources/muesli-native-app/computer-use-planner-runtime.swift`, `native/muesli-native/sources/muesli-native-app/computer-use-tool-registry.swift` and `native/muesli-native/sources/muesli-native-app/computer-use-settings.swift` carry the planner, the tool list and the settings surface.

**Quill and Cotypist.** `native/muesli-native/sources/muesli-native-app/quill-assistant.swift` defines `QuillAssistantAction` and `QuillAssistantError`. `native/muesli-native/sources/muesli-native-app/quil-transformation.swift` applies the instruction to the selected text. `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` defines `CotypistService`, which answers the input method over a Unix socket. `native/cotypist-input-method/` holds the helper that shows the suggestion.

**iCloud sync.** `native/muesli-native/sources/muesli-native-app/muesli-icloud-sync-engine.swift` defines `ICloudSyncKindCounts` and moves sync rows through CloudKit. `native/muesli-native/sources/muesli-native-app/muesli-ck-sync-engine.swift` and `native/muesli-native/sources/muesli-native-app/dashboard-icloud-sync-button.swift` complete the path.

**Audio bridges and LocalVQE.** `native/muesli-native/sources/audio-graph-exception-bridge` wraps `AVAudioEngine` input calls and reports an `NSError` instead of an exception. `native/muesli-native/sources/local-vqe-bridge/LocalVQEBridge.c` loads the LocalVQE library with `dlopen` and `dlsym`. `native/muesli-native/sources/muesli-native-app/local-vqe-processor.swift` calls it.

---

## 5. HOOK AND PLUGIN INTEGRATION

**The meeting hook.** After a meeting is saved, `persistCompletedMeetingResultAndDispatchHook(_:existingMeetingID:preparedRecordingSave:)` calls `dispatchCompletedMeetingHook(meetingID:completedAt:details:config:)`. `MeetingHookRunner` in `native/muesli-native/sources/muesli-native-app/meeting-hook-runner.swift` implements `MeetingHookDispatching`. It returns at once unless `config.meetingHookEnabled` is set and `config.meetingHookPath` names an absolute path to an executable file. It encodes a `MeetingHookEvent` with `event` set to `meeting.completed` and writes the JSON to the hook on stdin. The wait is `max(config.meetingHookTimeoutSeconds, 1)` seconds.

The hook runs on a detached utility task, so the save does not wait for it. On a timeout the runner sends `SIGTERM` to the hook process group and then `SIGKILL`. It writes a line that starts with `timed out:` to the hook log in the support folder. A nonzero exit or a signal writes a `failed:` line in the same log. A missing or non-executable path writes `launch failed:`. A payload that cannot be encoded writes `encoding failed:`.

**The command line tool.** The `MuesliCLI` target builds the `muesli-cli` executable from `native/muesli-native/sources/muesli-cli`. `native/muesli-native/sources/muesli-cli/muesli-cli.swift` holds `CLIContext`, which resolves the database from `--db-path`, `--support-dir` or the support folder. Commands print a `SuccessEnvelope` through `emitSuccess` or a `FailureEnvelope` through `emitFailure`. `CLIError` maps `invalidInput`, `notFound`, `databaseUnavailable` and `databaseError` to exit codes 4, 3, 5 and 6. A missing database throws `databaseUnavailable` with a `fix` string. `withMigration` attaches a migration warning as that fix when a store read fails afterwards.

**App Intents.** The intents live in `native/muesli-native/sources/muesli-native-app-shell/app-intents/`. `MuesliAppShortcuts` in `native/muesli-native/sources/muesli-native-app-shell/app-intents/muesli-app-shortcuts.swift` declares the phrases for `StartDictationIntent`, `StopDictationIntent`, `StartMeetingIntent`, `StopMeetingIntent`, `GetLastDictationIntent` and `GetLastMeetingIntent`. The start and stop intents set `openAppWhenRun`, then call `MuesliShortcutsRuntime.waitForController(timeout:)`. That function polls `MuesliController.current` until its timeout passes. It then throws `MuesliShortcutsError.notRunning`. The read intents skip the controller and open a `DictationStore` through `MuesliShortcutsStore.open()` in `native/muesli-native/sources/muesli-native-app-shell/app-intents/muesli-shortcuts-store.swift`, so they answer while the app is closed.

---

## 6. ENFORCEMENT AND VERIFICATION

**Test targets.** `native/muesli-native/Package.swift` declares `MuesliTests` at `native/muesli-native/tests/muesli-tests` and `GemmaAudioEvaluationTests` at `native/muesli-native/tests/gemma-audio-evaluation-tests`. It also builds `AudioGraphTestSupport` from `native/muesli-native/tests/audio-graph-test-support` as a plain target. `native/ai-elements-swift/Package.swift` declares `AIElementsSwiftTests` at `native/ai-elements-swift/tests/ai-elements-swift-tests`.

**The build gate.** Run `bash scripts/fork.sh build` from the repository that holds the app folder, using the fork build script `scripts/fork.sh`, one level above the app folder. Its `cmd_build` function copies the tree to a build folder without `fork/` and builds the LocalVQE runtime when it is missing. It then runs `scripts/build_native_app.sh release` with `MUESLI_USE_XCODE_BUILD=1`, `MUESLI_SKIP_SIGN=1`, `MUESLI_REQUIRE_LOCALVQE=1` and an empty `MUESLI_SPARKLE_FEED_URL`. The app is therefore compiled by xcodebuild from the project that `xcodegen` makes out of `native/muesli-xcode/project.yml`, and `muesli-cli` is still built by SwiftPM. A settings file leaves out the app shell READMEs and the MLX `.metal` files. After the build it unregisters Xcode's intermediate app from Launch Services. At the end `verify_app` checks the deep code signature, the bundle identifier, an empty `SUFeedURL`, a complete LocalVQE runtime, every setting name from the settings list in the binary, every marker of the marker map in the staged app bundle and the Shortcuts metadata with its six actions. It then prints one line that starts with `ok`.

**The suite list.** `TEST_FILTERS` in `scripts/fork.sh` names the suites that the gate runs. The function `run_tests` joins the names with `|` and passes them as `--filter` to `swift test` with an explicit `--package-path` and `--scratch-path`. No command of `scripts/fork.sh` calls that function now. The gate command to run by hand stands in section 3 of [fork/README.md](fork/README.md).

The list stands in `scripts/fork.sh` alone and is not repeated here. A change that adds a suite adds its name there.

**The conversion tools.** `fork/conversion/` holds `logic_diff.py`, `convention_check.py`, `apply_mechanical.py`, `plan_slices.py` and `kebab_names.py`. Every tool runs with `python3 -I` from the repository root. `logic_diff.py` ends a repository run with `logic_changes=<n> files_checked=<m>`. `convention_check.py` ends with `violations=<n>`. `fork/conversion/README.md` describes the rest.

---

## 7. DECISION RECORDS

The numbers in this table are local to it. No other file carries them.

| ADR | Subject | Status |
|---|---|---|
| ADR-001 | The app folder is the source and is edited directly. `scripts/fork.sh` builds from it, and its `repin` command refuses. | Accepted |
| ADR-002 | A conversion changes comments, header lines and file names only. The token check is the gate. | Accepted |
| ADR-003 | Every source file opens with the three-line `MODULE` header. License and provenance lines stay directly below it, byte-identical. | Accepted |
| ADR-004 | Every Swift file takes a kebab-case name. `main.swift` and `Package.swift` keep their names. Type names do not change. | Accepted |
| ADR-005 | A file past 500 lines is not split. A split moves `private` and `fileprivate` members, which changes an interface. | Accepted |
| ADR-006 | No formatter runs and no line length rule applies. | Accepted |
| ADR-007 | A long file takes numbered `// MARK: - N. LABEL` dividers around the order it already has. No declaration moves. | Accepted |
| ADR-008 | A comment states why, sits on the line before the code, carries no issue number or PR number and describes current behavior. | Accepted |
| ADR-009 | The build signs with `scripts/MuesliLocalOnly.entitlements` and an empty `SUFeedURL`. The staged app carries no iCloud or APNs entitlement and no update feed. | Accepted |
| ADR-010 | The build runs with `MUESLI_USE_XCODE_BUILD=0`. The Xcode project is not on the build path, so the build ships without Shortcuts metadata. | Superseded by ADR-012 |
| ADR-011 | A test run passes the `TEST_FILTERS` list to `swift test` as its `--filter` value. | Accepted |
| ADR-012 | The build runs with `MUESLI_USE_XCODE_BUILD=1`, so the app bundle holds Shortcuts metadata, and the build fails without it. The app shell READMEs and the MLX `.metal` files are left out of the Xcode build. | Accepted |

---

## 8. RELATED

- [README.md](README.md): the app overview and feature list.
- [database-schema.md](database-schema.md): the SQLite schema and the serialization rules.
- [docs/meeting-chat-architecture.md](docs/meeting-chat-architecture.md): providers, tool contracts, memory budgets and source validation for meeting chat.
- [native/muesli-native/README.md](native/muesli-native/README.md): package targets, entrypoints and boundaries.
- [native/muesli-native/sources/muesli-native-app/README.md](native/muesli-native/sources/muesli-native-app/README.md): the app target and its key files.
- [native/muesli-native/sources/muesli-core/README.md](native/muesli-native/sources/muesli-core/README.md): the stores, the retrieval path and the model support.
- [native/muesli-native/sources/muesli-cli/README.md](native/muesli-native/sources/muesli-cli/README.md): the commands of `muesli-cli`.
- [native/ai-elements-swift/README.md](native/ai-elements-swift/README.md): the chat component package.
- [scripts/README.md](scripts/README.md): the app's build, packaging and release scripts.
- [fork/README.md](fork/README.md): the build command, the test gate command and the upstream base.
- [fork/code-conventions.md](fork/code-conventions.md): the written code conventions behind the decision records.
- [fork/conversion/README.md](fork/conversion/README.md): the conversion tools.
- [native/muesli-native/sources/muesli-native-app-shell/README.md](native/muesli-native/sources/muesli-native-app-shell/README.md): the executable entry and the intents.
- [native/muesli-native/sources/muesli-native-app-shell/app-intents/README.md](native/muesli-native/sources/muesli-native-app-shell/app-intents/README.md): each App Intent and its job.
- [native/muesli-native/tests/muesli-tests/README.md](native/muesli-native/tests/muesli-tests/README.md): the app test suites by area.
- [native/cotypist-input-method/README.md](native/cotypist-input-method/README.md): the input method helper and its socket.
- [native/muesli-native/sources/audio-graph-exception-bridge/README.md](native/muesli-native/sources/audio-graph-exception-bridge/README.md): the Objective-C boundary around the audio engine calls.
- [native/muesli-native/sources/local-vqe-bridge/README.md](native/muesli-native/sources/local-vqe-bridge/README.md): the C boundary to the LocalVQE library.
- [native/muesli-native/tests/audio-graph-test-support/README.md](native/muesli-native/tests/audio-graph-test-support/README.md): the fault-injecting audio engine for tests.
- [native/muesli-native/tests/gemma-audio-evaluation-tests/README.md](native/muesli-native/tests/gemma-audio-evaluation-tests/README.md): the tests of the audio evaluation target.
- [native/ai-elements-swift/sources/ai-elements-swift/README.md](native/ai-elements-swift/sources/ai-elements-swift/README.md): the source files of the chat components.
- [native/ai-elements-swift/tests/ai-elements-swift-tests/README.md](native/ai-elements-swift/tests/ai-elements-swift-tests/README.md): the tests of the chat component package.
- [native/ai-elements-swift/scripts/README.md](native/ai-elements-swift/scripts/README.md): the scripts that maintain the icon source.
- [scripts/fixtures/README.md](scripts/fixtures/README.md): the termination probe program.
- [scripts/indic_mel_parity/README.md](scripts/indic_mel_parity/README.md): the mel spectrogram comparison scripts.
