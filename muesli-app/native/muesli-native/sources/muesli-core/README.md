---
title: "muesli-core: Shared Storage, Retrieval and Model Support"
description: "Source folder of the MuesliCore target, which owns the database stores, meeting chat retrieval, global search, model downloads and credentials."
trigger_phrases:
  - "muesli core package"
  - "dictation store schema"
  - "meeting chat retrieval"
  - "model download coordinator"
version: 1.0.0.0
---

# muesli-core: Shared Storage, Retrieval and Model Support

---

## 1. OVERVIEW

`muesli-core/` is the source folder of the MuesliCore SwiftPM target. It owns the SQLite stores behind `muesli.db`, the records those stores return, the meeting chat index and retrieval path, global search, model download helpers, credentials and the Qwen3-ASR runtime.

The package manifest sets the target path to `sources/muesli-core`, depends on `ZIPFoundation`, links `sqlite3` and copies `resources/ZIPFoundation-LICENSE.txt`, `resources/med-asr` and `resources/skills` as resources. The app library target and the `muesli-cli` executable target both depend on this target. `MeetingChatStore` and `MeetingChatRetrieval` open the shared database through `withChatDatabase` on `DictationStore`, so chat tables sit beside dictation and meeting rows.

---

## 2. DIRECTORY TREE

```text
muesli-core/
+-- storage-models.swift              # Records shared by stores and views
+-- dictation-store.swift             # Schema and reads/writes for muesli.db
+-- meeting-chat-sql.swift            # Chat tables and triggers
+-- meeting-chat-store.swift          # Sessions, turns and history context
+-- meeting-chat-retrieval.swift      # Passage search for chat answers
+-- global-search-index.swift         # Index over saved records
+-- model-download-coordinator.swift  # Resumable model downloads
+-- managed-asr-model-downloads.swift # ASR model plans and downloads
+-- credential-vault.swift            # Keychain credential storage
+-- visual-memory-store.swift         # Screen capture catalog
+-- feedback-capture-store.swift      # Vidshot capture bundles
+-- qwen3-asr/                        # Qwen3-ASR CoreML runtime
`-- resources/                        # Licenses and skill instructions
```

The tree shows the main entries. The folder holds more files than it lists.

---

## 3. KEY FILES

| File | Responsibility |
|---|---|
| `dictation-store.swift` | `DictationStore` creates the database schema and reads and writes dictations, meetings, folders, participants, Quill conversations and sync rows. |
| `storage-models.swift` | Records and enums shared by the stores and the app, including `MeetingRecord`, `DictationRecord`, `TimelineEntry`, `SyncTextRecord` and `InsightsSnapshot`. |
| `muesli-paths.swift` | `MuesliPaths` builds the default support directory and database URLs. `MuesliNotifications` posts `dataDidChange`. |
| `content-privacy.swift` | `ContentPrivacy` holds the private mode flag and admits or refuses content writes through `beginWrite`. |
| `meeting-chat-sql.swift` | `MeetingChatSQL` creates the chat tables and triggers and provides row, transaction and JSON helpers. |
| `meeting-chat-store.swift` | `MeetingChatStore` saves sessions and turns and builds `historyContext` from completed turns. |
| `meeting-chat-retrieval.swift` | `MeetingChatRetrieval` refreshes dirty passages and returns `MeetingChatEvidence` for a question and scope. |
| `meeting-chat-passages.swift` | `MeetingChatPassages` splits a transcript, manual notes and generated notes into `MeetingChatPassage` values. |
| `meeting-chat-history-dependencies.swift` | Adds `meeting_chat_history_dependencies` so a turn records the sources it read and marks dependent turns when a source changes. |
| `global-search-index.swift` | `GlobalSearchIndex` keeps `global_search_documents` and its full-text index `global_search_fts` over saved records. |
| `global-search-service.swift` | `GlobalSearchService` merges index hits with screen history and collects `unavailableKinds`. |
| `model-download-coordinator.swift` | `ModelDownloadCoordinator` installs the files of a `ModelDownloadManifest` and reports `ModelDownloadProgress`. |
| `managed-asr-model-downloads.swift` | `ManagedASRModelPlan` checks local artifacts and `ManagedASRModelDownloader` fetches a plan. |
| `hugging-face-model-manifest-resolver.swift` | `HuggingFaceModelManifestResolver` turns a repository tree into a `ModelDownloadManifest`. |
| `credential-vault.swift` | `CredentialVault` and `KeychainCredentialVault` store provider credentials in Keychain. |
| `visual-memory-store.swift` | `VisualMemoryStore` keeps screen captures in `catalog.sqlite` under its root and searches their text. |
| `feedback-capture-store.swift` | `FeedbackCaptureStore` writes Vidshot bundles and their `vidshots` rows. |
| `qwen3-asr/` | Holds `MuesliQwen3AsrModels`, `MuesliQwen3AsrConfig` and `MuesliQwen3AsrManager` for the CoreML speech path. |

---

## 4. RELATED

- [Parent package README](../../README.md): the muesli-native package folder above this one.
- [qwen3-asr README](qwen3-asr/README.md): orientation for the Qwen3-ASR runtime in this folder.
- [ARCHITECTURE.md](../../../../ARCHITECTURE.md): the app architecture document.
- [fork README](../../../../fork/README.md): section 3 holds the test gate command.
