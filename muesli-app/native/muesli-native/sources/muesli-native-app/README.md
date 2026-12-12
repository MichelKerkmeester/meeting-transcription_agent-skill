---
title: "muesli-native-app: macOS App Target"
description: "Source folder of the MuesliNativeApp target, holding app startup, the central controller, feature controllers and the SwiftUI windows."
trigger_phrases:
  - "muesli native app target"
  - "menu bar app startup"
  - "dictation and meeting controllers"
  - "dashboard and settings views"
version: 1.0.0.0
---

# muesli-native-app: macOS App Target

---

## 1. OVERVIEW

`muesli-native-app/` is the source folder of the `MuesliNativeApp` target. The package manifest two folders up, `../../Package.swift`, declares that target with the source path `sources/muesli-native-app`, declares the bundled resources under `resources/` and lists the package dependencies. The `MuesliNativeAppShell` executable target depends on this target and calls the `run` method on `MuesliAppEntry` at launch.

The folder holds the app lifecycle, the `MuesliController` that coordinates the services, the observable `AppState` and the SwiftUI views that render the dashboard, the dictation and meeting screens and the settings panes. It also holds the local and hosted transcription backends, the meeting chat client and tools, the computer use executor and the CloudKit sync engine. Files import `MuesliCore` for shared records, configuration and storage.

---

## 2. STARTUP FLOW

`app-entry.swift` holds the code that runs at launch. The shell target calls `run` on `MuesliAppEntry`, which creates `NSApplication`, assigns `AppDelegate` and enters `NSApplicationMain`.

```text
MuesliNativeAppShell (executable target)
                  │
                  ▼
┌──────────────────────────────────┐
│ MuesliAppEntry.run()             │
└─────────────────┬────────────────┘
                  ▼
┌──────────────────────────────────┐
│ AppDelegate                      │
│ applicationDidFinishLaunching    │
└─────────────────┬────────────────┘
                  ▼
┌──────────────────────────────────┐
│ RuntimePaths.resolve()           │
│ AppFonts.registerIfNeeded        │
└─────────────────┬────────────────┘
                  ▼
┌──────────────────────────────────┐
│ MuesliController(runtime:)       │
│ controller.start()               │
└─────────────────┬────────────────┘
                  ▼
┌──────────────────────────────────┐
│ AppState                         │
└──────────────────────────────────┘
```

`applicationDidFinishLaunching` resolves `RuntimePaths`, registers `AppFonts`, creates a `MuesliController` with the resolved runtime paths and calls `controller.start()`. It creates a `SPUStandardUpdaterController` only when the bundle sets a nonempty `SUFeedURL`. When `RuntimePaths.resolve()` throws, the delegate shows an alert and calls `ApplicationTermination.request()`. `applicationShouldTerminate` runs `controller.shutdown()` inside `ShutdownDeadline.run(seconds:)` and replies to AppKit from a task.

---

## 3. DIRECTORY TREE

```text
muesli-native-app/
+-- app-entry.swift                 # Startup entry from the shell target
+-- app-delegate.swift              # Launch, menus, termination
+-- muesli-controller.swift         # Central app controller
+-- app-state.swift                 # Observable view state
+-- config-store.swift              # Config load and save
+-- runtime-paths.swift             # Bundle and dev asset paths
+-- app-fonts.swift                 # Bundled font registration
+-- dashboard-root-view.swift       # Window root and tab switching
+-- sidebar-view.swift              # Sidebar sections, rows and folders
+-- settings-view.swift             # Settings panes
+-- meeting-session.swift           # Meeting chunk collection and result
+-- transcription-runtime.swift     # Speech results and coordinator
+-- resources/                      # Bundled app resources
|   +-- fonts/                      # Inter font files
|   `-- licenses/                   # Bundled license texts
`-- README.md
```

The tree shows the main entries. The folder holds more files than it lists.

---

## 4. KEY FILES

| File | Responsibility |
|---|---|
| `app-entry.swift` | Defines `MuesliAppEntry` with the `run` method. Creates `NSApplication`, installs `AppDelegate` and calls `NSApplicationMain`. |
| `app-delegate.swift` | Defines `AppDelegate`, `SparkleUpdateDelegate` and `UpdateFailureGuidance`. Handles launch, menus, reopen and termination. |
| `muesli-controller.swift` | Defines `MuesliController`. Owns the config store, dictation, meeting recording, hotkey monitors, the floating indicator and the meeting chat coordinator. |
| `app-state.swift` | Defines `AppState` and the navigation enums `DashboardTab`, `SettingsPane`, `ModelsCategory` and `MeetingsNavigationState`. |
| `config-store.swift` | Defines `ConfigStore`. Loads and saves the app configuration and keeps API keys in a `CredentialVault`. |
| `runtime-paths.swift` | Defines `RuntimePaths.resolve()`. Reads bundle resources or searches parent folders for a development asset root. |
| `app-fonts.swift` | Defines `AppFonts`. Registers the Inter faces from `resources/fonts`, turns on tabular figures and caches `NSFont` instances. |
| `muesli-theme.swift` | Defines `MuesliTheme` colors and text styles plus the one dark appearance name. |
| `muesli-setting.swift` | Defines `MuesliSetting` and the `apply` function in `MuesliSettings`. The apply path checks a selection before the setter runs and verifies the saved value. |
| `muesli-settings-definitions.swift` | Adds the `MuesliSetting` definitions to `MuesliController` so the settings UI and the voice tools share one catalog. |
| `dashboard-root-view.swift` | Defines `DashboardRootView`. Switches the selected `DashboardTab` into a detail view, keeps the one chat composer and the Meetings action bar on the bottom edge, and presents the search sheet, the feature tour overlay and the incident sheet. |
| `meetings-view.swift` | Defines `MeetingsView`: the Meetings list with its search row, Today band, one-line rows, detail pane, action panel and keys, and `MeetingBrowserLogic` for filtering, sorting and day groups. |
| `muesli-list-components.swift` | The keyboard list pieces every list screen shares: `MuesliShortcut`, `MuesliKeyCap`, `MuesliListRow`, `MuesliActionBar` and `MuesliActionPanel`. |
| `activity-list-layout.swift` | The pure rules of the Timeline and Dictations lists: their shortcuts, one row per activity, the Return action, the panel actions, the key routing, the gray stats line, the bar notice and the paste to the front app. |
| `activity-list-components.swift` | What the Timeline and Dictations lists share in views: `ActivityListModel` with its key handling, `ActivityRowView`, the details under a row and the action panel overlay. |
| `global-search-layout.swift` | The pure rules of the global search panel: `GlobalSearchScope` for the scope menu, one-line rows, the count line, the action panel items and the key routing. |
| `sidebar-order.swift` | `SidebarOrder` with the saved order, `SidebarSection` with the Library, Capture and App headers, `SidebarShortcuts` with the View menu keys the rows show and the drag and drop reorder modifiers. |
| `muesli-list-keyboard.swift` | `MuesliListSelection`, `MuesliKeyRouting` and `MuesliKeyMonitor`: moving a list selection, keeping it through a refresh and taking only the keys no menu item owns. |
| `settings-view.swift` | Defines `SettingsView` and the controls for each `SettingsPane`. |
| `meeting-session.swift` | Defines `MeetingChunkCollector`, `MeetingSessionResult` and `MeetingSession`. |
| `meeting-detail-view.swift` | Defines `MeetingDetailView` with the notes and transcript modes plus the live transcript section. |
| `meeting-detail-chrome.swift` | The pure rules of the meeting page: its shortcuts, the Return action, the Command-K groups, the key routing and the header crumb and meta line. |
| `meeting-chat-coordinator.swift` | Defines `MeetingChatWorker` and `MeetingChatCoordinator`. Owns chat sessions, turns and file attachments. |
| `transcription-runtime.swift` | Defines `SpeechSegment`, `SpeechTranscriptionResult`, `AppleSpeechUseLifecycle` and `TranscriptionCoordinator`. |
| `models.swift` | Defines `BackendOption` and the language enums used by the model pickers. |
| `computer-use-executor.swift` | Defines `ComputerUseToolExecutor`, `ComputerUseExecutor` and `ComputerUseExecutionResult`. |
| `muesli-icloud-sync-engine.swift` | Defines the iCloud sync result types and `ICloudChangeTokenStore`. |

---

## 5. RELATED

- [Parent package README](../../README.md)
- [Architecture document](../../../../ARCHITECTURE.md)
- Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.
