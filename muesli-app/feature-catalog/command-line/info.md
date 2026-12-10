---
title: "Show resolved paths"
description: "The info command reports the support folder and the database file that muesli-cli resolved, with the bundle and executable paths it found."
trigger_phrases:
  - "show resolved paths"
  - "muesli-cli info"
  - "where is the muesli database"
  - "muesli support folder"
version: 1.0.0.0
---

# Show resolved paths (muesli-cli info)

## 1. OVERVIEW

The info command reports the support folder and the database file that muesli-cli resolved, with the bundle and executable paths it found.

A caller runs it before a read command to learn which library that command will open. It opens no database and only checks whether the database file exists.

---

## 2. HOW IT WORKS

`muesli-cli info` builds a `CLIContext` from the global options and prints one JSON success envelope through `emitSuccess`. The `Payload` holds `supportDirectory`, `databasePath`, `databaseExists`, `appBundlePath`, `executablePath` and `schemaVersion`.

`CLIContext` resolves the paths in a fixed order. `--db-path` wins first, then `--support-dir`, then `MUESLI_DB_PATH`, then `MUESLI_SUPPORT_DIR`. With none of them set it uses the default support folder that `MuesliPaths.defaultSupportDirectoryURL()` returns. Without a database path the database file is `muesli.db` inside the support folder.

`appBundlePath()` walks the executable path for a `Contents` component and returns the enclosing `.app` path. When it finds none it returns `/Applications/Muesli.app` if that folder exists and nil if not, so the payload can lack `appBundlePath`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 482: InfoCommand declares the command, the Payload and the print call |
| `native/muesli-native/sources/muesli-core/muesli-paths.swift` | Shared | line 7: defaultSupportDirectoryURL returns the fallback support folder |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `makeSearchDatabase` builds `CLIContext(dbPath:supportDir:)` with a database path and a support folder |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/info.md`
- Origin: upstream

Related references:
- [spec.md](spec.md) - Prints every command as JSON
- [meetings-list.md](meetings-list.md) - Lists stored meetings
