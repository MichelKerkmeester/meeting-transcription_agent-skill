---
title: "Muesli Native Tests: App Test Suites"
description: "Swift Testing suites for the Muesli native app, core and CLI targets."
trigger_phrases:
  - "muesli native tests"
  - "app test suites"
  - "swift testing target"
  - "test folder layout"
version: 1.0.0.0
---

# Muesli Native Tests: App Test Suites

---

## 1. OVERVIEW

This folder holds the source files of the SwiftPM test target that the package manifest declares. The target depends on `MuesliCore`, `MuesliNativeApp`, `MuesliCLI`, `MuesliLLM`, `GemmaAudioEvaluation`, `AudioGraphExceptionBridge`, `AudioGraphTestSupport`, `LocalVQEBridge`, `ZIPFoundation` and `MLXNN`. Suites use the Swift Testing framework with `@Suite`, `@Test` and `#expect`.

Files group by feature area. The areas include dictation capture and storage, meeting recording and chat, model backends and downloads, computer use, dictionaries, feedback capture, CloudKit sync and window or settings behavior. `test-credential-vault.swift` supplies shared test vaults and store factories for other suites. Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `activity-list-layout-tests.swift` | The Timeline and Dictations lists: rows and their accessories, the panel actions per kind, the keys against the menus, the stats line, the bar notice and its saved dismissal, and the paste target. |
| `accessibility-permission-guide-tests.swift` | Guide layout, drop policy, copy and retry policy for the accessibility permission guide. |
| `app-scoped-dictation-recorder-tests.swift` | App-scoped dictation recording with a fake streaming recorder and buffer counter. |
| `appearance-effects-tests.swift` | Sound playback and menu bar icon rendering. |
| `apple-speech-analyzer-backend-tests.swift` | Apple Speech analyzer backend, preparation order and request counters. |
| `audio-ducking-controller-tests.swift` | Audio ducking with a fake device client for mute and volume calls. |
| `audio-file-import-controller-tests.swift` | Audio file import controller behavior. |
| `audio-graph-exception-bridge-tests.swift` | AVFAudio exception boundary reads and input routing. |
| `audio-queue-input-recorder-tests.swift` | Audio queue input recorder callbacks. |
| `audio-route-classifier-tests.swift` | Audio route classification. |
| `backend-tests.swift` | WhisperKit, FluidAudio, Nemotron, SenseVoice and Gemma backends plus a backend coverage suite. |
| `bodhan-artifact-validation-tests.swift` | Bodhan artifact validation. |
| `bodhan-backend-tests.swift` | Bodhan backend behavior. |
| `bodhan-lifecycle-tests.swift` | Bodhan runtime lifecycle with stub and preview runtimes. |
| `browser-meeting-activity-collector-tests.swift` | Browser meeting activity collection. |
| `buffered-adapter-confidence-tests.swift` | FluidAudio word timing parity and confidence checks. |
| `buffered-dictation-finalizer-tests.swift` | Buffered dictation finalization. |
| `buffered-dictation-preview-delivery-tests.swift` | Buffered dictation preview delivery. |
| `buffered-dictation-recovery-tests.swift` | Buffered dictation recovery. |
| `buffered-live-transcription-policy-tests.swift` | Buffered live transcription policy and backend load recording. |
| `buffered-meeting-partial-engine-tests.swift` | Buffered meeting partial engine updates and decode gating. |
| `buffered-microphone-capture-tests.swift` | Buffered microphone capture and streaming recorder buffers. |
| `buffered-transcription-backend-integration-tests.swift` | Buffered transcription backend integration with smoke output and replay. |
| `buffered-transcription-continuity-tests.swift` | Buffered transcription continuity across invalid windows and PCM inputs. |
| `buffered-transcription-session-tests.swift` | Buffered session windows, previews, cancellation and recovery oracles. |
| `calendar-event-query-tests.swift` | Calendar event queries. |
| `calendar-monitor-lifecycle-tests.swift` | Calendar monitor lifecycle. |
| `calendar-permission-state-tests.swift` | Calendar permission state. |
| `camera-activity-monitor-tests.swift` | Camera activity monitoring with a fake observer. |
| `captures-cli-tests.swift` | Captures CLI reads, legacy table migration and command output. |
| `chat-attachment-tests.swift` | Chat attachments and reply probes. |
| `chat-pdf-processing-tests.swift` | Chat PDF processing and document loop probes. |
| `chatgpt-auth-tests.swift` | ChatGPT authentication. |
| `chatgpt-codex-transport-tests.swift` | ChatGPT Responses transport. |
| `claude-code-summarizer-tests.swift` | Claude Code summarization. |
| `cleanup-formatting-replay-tests.swift` | Cleanup formatting replay. |
| `cleanup-formatting-tests.swift` | Cleanup output keeps lists, paragraphs and layout while filtering cues. |
| `cleanup-mlx-evaluation-tests.swift` | MLX cleanup evaluation, Bodhan decoder smoke and Gemma MTP evaluation. |
| `cleanup-model-update-tests.swift` | Cleanup model updates. |
| `computer-use-executor-tests.swift` | Computer use execution. |
| `computer-use-local-planner-benchmark-tests.swift` | Local computer use planner benchmarks. |
| `computer-use-local-planner-tests.swift` | Local computer use planner. |
| `computer-use-planner-tests.swift` | Tool registry, observation capture, responses, requests, traces, runtime and diagnostics. |
| `computer-use-settings-tests.swift` | Computer use settings definitions, shortcut conflicts and mutations. |
| `config-store-tests.swift` | Config store behavior. |
| `content-privacy-tests.swift` | Privacy sessions, admitted writes and private dictation storage. |
| `contribution-milestone-tests.swift` | Contribution milestone boundaries and stored milestones. |
| `control-center-sensor-attribution-monitor-tests.swift` | Control Center sensor attribution monitoring. |
| `core-audio-system-recorder-tests.swift` | Core Audio system recording. |
| `cotypist-history-tests.swift` | Cotypist history. |
| `cotypist-model-comparison-tests.swift` | Cotypist model comparison. |
| `cotypist-setup-guide-layout-tests.swift` | Cotypist setup guide layout. |
| `cotypist-shaper-tests.swift` | Cotypist text shaping. |
| `credential-migration-tests.swift` | Credential migration. |
| `custom-llm-header-propagation-tests.swift` | Custom LLM header propagation through a URL protocol. |
| `custom-llm-request-headers-tests.swift` | Custom LLM request headers. |
| `custom-llmapi-key-command-tests.swift` | Custom LLM API key resolution. |
| `custom-meeting-template-codec-tests.swift` | Custom meeting template encoding and decoding. |
| `custom-word-corpus-tests.swift` | Custom word corpus statistics and report output. |
| `custom-word-dictionary-tests.swift` | Custom word dictionary. |
| `custom-word-matcher-tests.swift` | Jaro-Winkler matching and custom word application. |
| `custom-word-metadata-tests.swift` | Custom word metadata. |
| `diagnostic-incident-tests.swift` | Diagnostic incidents and reporting. |
| `diarizer-runtime-policy-tests.swift` | Diarizer runtime policy, preload diagnostics and coordination. |
| `dictation-app-formatting-tests.swift` | App-specific dictation formatting rules. |
| `dictation-attribution-policy-tests.swift` | Dictation attribution policy. |
| `dictation-audio-graph-exception-tests.swift` | Dictation audio graph startup, recovery and stop cleanup failures. |
| `dictation-audio-route-controller-tests.swift` | Audio route selection for dictation with a fake device inspector. |
| `dictation-audio-session-manager-tests.swift` | Session startup states, capture failures and stale events with fakes. |
| `dictation-backend-preparation-tests.swift` | Dictation backend preparation. |
| `dictation-capture-health-tests.swift` | Dictation capture health with a HAL driver. |
| `dictation-correction-monitor-tests.swift` | Dictation correction monitoring. |
| `dictation-dev-fault-tests.swift` | Dictation development faults. |
| `dictation-paste-spacing-policy-tests.swift` | Dictation paste spacing policy. |
| `dictation-paste-spacing-tests.swift` | Dictation paste spacing. |
| `dictation-recovery-tests.swift` | Dictation recovery and write lock state. |
| `dictation-startup-watchdog-tests.swift` | Startup watchdog with a test scheduler, reports and clock. |
| `dictation-store-tests.swift` | Dictation store persistence, timeline queries, Quill turns and sync reads. |
| `dictation-streaming-recovery-integration-tests.swift` | Streaming recovery pipeline with a test rig, microphone and routing fakes. |
| `dictation-test-lifecycle-tests.swift` | Dictation history clearing and stale failure handling. |
| `dictation-word-analytics-tests.swift` | Dictation word analytics. |
| `dictionary-browser-tests.swift` | Dictionary browsing. |
| `dictionary-correction-detector-tests.swift` | Correction detection, snapshot stabilization, suggestion config and substitution. |
| `dictionary-file-operations-tests.swift` | Dictionary file operations. |
| `dictionary-suggestion-prompt-controller-tests.swift` | Dictionary suggestion prompt controller. |
| `disabled-calendar-filter-tests.swift` | Disabled calendar filtering. |
| `fallback-streaming-dictation-recorder-tests.swift` | Fallback streaming dictation capture with a fake recorder. |
| `feature-tour-tests.swift` | Feature discovery, tour scrolling, version comparison and frame tracking. |
| `feedback-capture-context-tests.swift` | Feedback capture context. |
| `feedback-capture-events-tests.swift` | Feedback capture events. |
| `feedback-capture-finalizer-tests.swift` | Feedback capture and context finalization. |
| `feedback-capture-ink-export-tests.swift` | Feedback ink export and input. |
| `feedback-capture-ink-tests.swift` | Feedback ink strokes, overlay and persistence. |
| `feedback-capture-input-tests.swift` | Feedback input with a blocking audio writer and microphone origin race. |
| `feedback-capture-lifecycle-tests.swift` | Feedback capture lifecycle with microphone and picker fixtures. |
| `feedback-capture-pill-tests.swift` | Feedback capture pill. |
| `feedback-capture-renderer-tests.swift` | Feedback capture rendering. |
| `feedback-capture-store-tests.swift` | Feedback capture storage with shared fixtures. |
| `feedback-capture-transcript-tests.swift` | Feedback transcript capture, speech detection and model gates. |
| `filler-word-filter-tests.swift` | Filler word filtering. |
| `fluid-audio-model-load-tests.swift` | FluidAudio model loading. |
| `fork-query-plan-tests.swift` | Folder meeting list query plan and chronological index. |
| `gemma-audio-end-to-end-tests.swift` | Gemma audio end to end. |
| `gemma-meeting-chat-tests.swift` | Gemma meeting chat with a native probe. |
| `gemma-native-audio-tests.swift` | Gemma native audio. |
| `global-search-layout-tests.swift` | The global search panel: the scope menu order and its request, the one-line rows, the count line, the panel actions, the keys and that no panel key belongs to a menu item. |
| `global-search-presentation-tests.swift` | Global search presentation. |
| `global-search-tests.swift` | Global search. |
| `global-search-worker-tests.swift` | Global search worker. |
| `google-calendar-tests.swift` | Google Calendar decoding and video call fixtures. |
| `granola-import-tests.swift` | Granola import. |
| `hotkey-shortcut-recorder-tests.swift` | Hotkey shortcut recording. |
| `icloud-sync-callback-deadline-tests.swift` | iCloud sync callback deadlines and bridge working copies. |
| `insights-tests.swift` | Local insights snapshots and code-switch metrics. |
| `interaction-permission-monitor-tests.swift` | Permission monitoring with reader probes and snapshot delivery. |
| `interactive-audio-session-ownership-tests.swift` | Interactive audio session ownership. |
| `launch-at-login-manager-tests.swift` | Launch at login management with a fake manager. |
| `live-dictation-final-paste-tests.swift` | Live dictation final paste. |
| `live-dictation-keyboard-input-tests.swift` | Live dictation keyboard input. |
| `live-dictation-text-target-tests.swift` | Live dictation text target handling. |
| `llm-generation-limit-tests.swift` | LLM generation limits. |
| `local-chat-tool-tests.swift` | Local chat tools with a tool fixture. |
| `local-storage-usage-tests.swift` | Storage category scans and byte accounting. |
| `med-asr-integration-tests.swift` | MedASR integration with FluidAudio samples. |
| `med-asr-tests.swift` | MedASR preparation, license and signaling. |
| `media-playback-controller-tests.swift` | Media playback control with a fake client. |
| `meeting-audio-recovery-deadlines-tests.swift` | Meeting audio recovery deadlines. |
| `meeting-auto-stop-policy-tests.swift` | Meeting auto-stop policy with an observer rig. |
| `meeting-candidate-resolver-tests.swift` | Meeting candidate resolution and calendar association. |
| `meeting-capture-lifecycle-tests.swift` | Meeting capture lifecycle with buffered and failing recorders. |
| `meeting-capture-shutdown-tests.swift` | Meeting capture shutdown. |
| `meeting-chat-client-tests.swift` | Chat replies, prompts, summaries and titles. |
| `meeting-chat-context-budget-tests.swift` | Chat context budgets and summary context validation. |
| `meeting-chat-exporter-tests.swift` | Meeting chat export. |
| `meeting-chat-history-loading-tests.swift` | Meeting chat history loading. |
| `meeting-chat-native-budget-tests.swift` | Native meeting chat budgets. |
| `meeting-chat-navigation-tests.swift` | Meeting chat navigation. |
| `meeting-chat-notes-action-tests.swift` | Chat notes actions and source grouping. |
| `meeting-chat-presentation-tests.swift` | Chat presentation and undo editing. |
| `meeting-chat-retrieval-tests.swift` | Chat retrieval and coverage tools. |
| `meeting-chat-review-tests.swift` | Chat replies, history, tool presentation, attachments and rolling memory. |
| `meeting-chat-store-tests.swift` | Meeting chat storage. |
| `meeting-contact-identity-tests.swift` | Meeting contact identity. |
| `meeting-contact-resolver-tests.swift` | Contact resolution with a fake reader. |
| `meeting-detail-chrome-tests.swift` | The meeting page chrome: the Return action, the action panel groups per state, the key routing against the menus, the header meta line, the floating composer, the panel state and the list gaps. |
| `meeting-detector-tests.swift` | Meeting detection. |
| `meeting-exporter-tests.swift` | Meeting export. |
| `meeting-follow-up-tests.swift` | Follow-up policy, threads and summary prompts. |
| `meeting-hook-integration-tests.swift` | Meeting hook integration with a dispatcher spy. |
| `meeting-hook-runner-tests.swift` | Meeting hook execution. |
| `meeting-markdown-auto-exporter-tests.swift` | Markdown auto export. |
| `meeting-media-session-tracker-tests.swift` | Meeting media session tracking. |
| `meeting-media-signal-filter-tests.swift` | Meeting media signal filtering. |
| `meeting-mic-health-tracker-tests.swift` | Microphone health tracking. |
| `meeting-mic-recovery-coordinator-tests.swift` | Microphone recovery coordination and recent meeting identity. |
| `meeting-microphone-delivery-tests.swift` | Microphone delivery contracts with producers, queues and AEC. |
| `meeting-neural-aec-tests.swift` | Neural AEC with a passthrough processor. |
| `meeting-notes-inline-markdown-tests.swift` | Inline Markdown in meeting notes. |
| `meeting-notification-controller-tests.swift` | Meeting notification controller. |
| `meeting-participant-store-tests.swift` | Meeting participant storage. |
| `meeting-preview-text-tests.swift` | Meeting preview text. |
| `meeting-prompt-state-machine-tests.swift` | Meeting prompt state machine. |
| `meeting-recording-transcriber-tests.swift` | Meeting recording transcription with a window probe. |
| `meeting-recording-writer-tests.swift` | Meeting recording writes with a subtracting AEC processor. |
| `meeting-resume-policy-tests.swift` | Meeting resume policy. |
| `meeting-session-diagnostics-tests.swift` | Meeting session diagnostics. |
| `meeting-session-title-tests.swift` | Processing stages, session titles and recovery policy. |
| `meeting-signal-refresh-policy-tests.swift` | Signal refresh, monitoring mode and audio attribution. |
| `meeting-streaming-partial-session-tests.swift` | Streaming partial sessions with scripted, delayed and failing engines. |
| `meeting-summary-client-tests.swift` | Summary retries, log categories, output limits, streaming and transcript caps. |
| `meeting-system-audio-watchdog-tests.swift` | Meeting system audio watchdog. |
| `meeting-template-file-operations-tests.swift` | Meeting template file operations with a message box. |
| `meeting-templates-default-fallback-tests.swift` | Default meeting template fallback. |
| `meeting-termination-policy-tests.swift` | Meeting termination policy. |
| `meeting-title-layout-tests.swift` | Meeting title layout. |
| `meeting-transcript-health-monitor-tests.swift` | Transcript health monitoring. |
| `meeting-transcription-selection-observation-tests.swift` | Transcription selection observation. |
| `meeting-video-audio-tests.swift` | Video capture spans, mixing and AEC feedback timing. |
| `meeting-video-store-tests.swift` | Meeting video storage. |
| `meeting-vocabulary-corpus-tests.swift` | Vocabulary corpus apply and live rows. |
| `meeting-vocabulary-tests.swift` | Meeting vocabulary hints and traces. |
| `meetings-list-layout-tests.swift` | The Meetings keyboard list: selection, key routing, menu shortcut collisions, the action panel filter, the Today band grouping and the bottom edge. |
| `meetings-navigation-tests.swift` | Meetings navigation, browser logic, participant suggestions and OpenRouter probes. |
| `mic-turn-normalizer-tests.swift` | Microphone turn normalization. |
| `microphone-activity-monitor-tests.swift` | Microphone activity monitoring with a fake observer. |
| `model-download-coordinator-tests.swift` | Model downloads with a URL protocol, trackers and completion flags. |
| `model-library-preparation-tests.swift` | Model library preparation. |
| `models-tests.swift` | Option catalogs, app config, hotkeys, templates, dictation state and summary policy. |
| `muesli-bridge-device-identity-tests.swift` | Bridge device identity, app state and refresh policy. |
| `muesli-ck-sync-engine-tests.swift` | CloudKit sync engine cycles, pending state and cancellation probes. |
| `muesli-cleanup-v2-tests.swift` | Cleanup V2 and managed cleanup V12. |
| `muesli-cli-tests.swift` | CLI spec payload, model parity, native routing and error mapping. |
| `muesli-color-roles-tests.swift` | Color role tokens. |
| `muesli-dark-only-appearance-tests.swift` | Dark-only appearance decoding, the absent theme setting and the role map. |
| `muesli-neutral-accent-tests.swift` | The removed accent presets: old configs load and save without the key, no accent setting, and the neutral accent roles. |
| `muesli-history-skill-tests.swift` | History skill behavior. |
| `muesli-task-runner-tests.swift` | Shared task execution, chat dependency migration and source deletion. |
| `muesli-typography-tests.swift` | Typography tokens. |
| `nemotron-streaming-tests.swift` | Streaming dictation control and Nemotron WAV loading with recorder and transcriber fakes. |
| `notch-indicator-tests.swift` | Notch indicator geometry, notices and pointer behavior. |
| `onboarding-flow-tests.swift` | Onboarding resume steps and model gating. |
| `onboarding-progress-tests.swift` | Onboarding progress. |
| `open-router-auth-tests.swift` | OpenRouter authentication, deletion errors and request recording. |
| `open-router-transcription-client-tests.swift` | OpenRouter transcription requests and cancellation. |
| `parakeet-model-preparation-tests.swift` | Parakeet model preparation. |
| `paste-controller-tests.swift` | Paste controller behavior. |
| `paste-shortcut-tests.swift` | Paste shortcuts. |
| `pcm-chunk-recorder-tests.swift` | PCM chunk recording. |
| `permission-restart-recovery-tests.swift` | Permission recovery after restart. |
| `phonon25-integration-tests.swift` | Phonon25 integration. |
| `product-analytics-model-tests.swift` | Analytics model catalog privacy. |
| `product-analytics-tests.swift` | Analytics emitter, attempts, consent and finite event fields. |
| `push-to-talk-enablement-policy-tests.swift` | Push-to-talk enablement policy. |
| `qol-tests.swift` | Readiness, token storage, indicator visibility, frame size, chunks, logo and idle state. |
| `quil-transformation-tests.swift` | Quil transformation, availability, direct audio, preview and question probes. |
| `quill-assistant-tests.swift` | Quill assistant. |
| `qwen-mlx-download-tests.swift` | Qwen MLX artifact download and cache reuse. |
| `qwen3-vendor-tests.swift` | Qwen3 vendor, language and language selection. |
| `recording-indicator-style-tests.swift` | Recording indicator style. |
| `recording-ux-tests.swift` | Recording UX with a transcript test view. |
| `route-aware-dictation-recorder-tests.swift` | Route-aware dictation recording with fake child recorders. |
| `route-aware-meeting-mic-recorder-tests.swift` | Route-aware meeting microphone handoff, timeout and live observations. |
| `settings-model-field-tests.swift` | Settings model fields. |
| `settings-permission-refresh-reason-tests.swift` | Settings permission refresh reasons. |
| `shortcut-feature-enablement-policy-tests.swift` | Shortcut feature enablement policy. |
| `shutdown-deadline-tests.swift` | Shutdown deadlines with stuck work. |
| `sidebar-layout-tests.swift` | The sidebar sections and their saved order, drops and moves within a section, the View menu keys behind every hint and the count or key a row shows. |
| `speaker-attribution-tests.swift` | Speaker attribution. |
| `standard-menu-shortcut-tests.swift` | Standard menu shortcuts with a meeting action probe. |
| `streaming-vad-controller-tests.swift` | Streaming VAD boundaries and event scripts. |
| `system-turn-normalizer-tests.swift` | System turn normalization. |
| `telemetry-privacy-tests.swift` | Telemetry privacy with an echo protocol. |
| `telemetry-runtime-configuration-tests.swift` | Telemetry runtime configuration. |
| `test-credential-vault.swift` | Shared test vault and config, OpenRouter and ChatGPT factories. |
| `time-turner-pause-state-tests.swift` | Time Turner pause state. |
| `time-turner-recap-source-tests.swift` | Time Turner recap sources. |
| `time-turner-recap-tests.swift` | Time Turner recaps with immediate and reconciliation generators. |
| `transcript-chat-message-tests.swift` | Transcript chat messages. |
| `transcript-formatter-tests.swift` | Transcript formatting. |
| `transcript-reconciler-tests.swift` | Transcript reconciliation. |
| `transcription-runtime-tests.swift` | Speech segments, inference gating, coordination, language and artifact filtering. |
| `upcoming-meetings-window-tests.swift` | Upcoming meetings window. |
| `update-failure-guidance-tests.swift` | Update failure guidance, action routing and sidebar hit areas. |
| `visual-memory-store-tests.swift` | Visual memory snapshots, storage and compaction batches. |
| `whisper-preview-presentation-tests.swift` | Whisper preview presentation. |
| `whisper-preview-segment-seeker-tests.swift` | Whisper preview segment seeking. |
| `window-appearance-tests.swift` | Window appearance, sidebar order, layouts and settings editor identity. |

---

## 3. RELATED

- [native/muesli-native README](../../README.md)
- [Architecture document](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
