---
title: "Show the command spec"
description: "The spec command prints every muesli-cli command with its usage line, summary and examples as JSON."
trigger_phrases:
  - "show the command spec"
  - "muesli-cli spec"
  - "list muesli-cli commands"
  - "command spec json"
version: 1.0.0.0
---

# Show the command spec (muesli-cli spec)

## 1. OVERVIEW

The spec command prints every muesli-cli command with its usage line, summary and examples as JSON.

A caller reads it before running a command. The CLI also points at it in the fix text of a usage error.

---

## 2. HOW IT WORKS

`muesli-cli spec` builds a `CLIContext` from the global options and prints one JSON success envelope through `emitSuccess`. The payload is a `CommandSpecPayload`, which holds `schemaVersion` and a `commands` list. Each `SpecCommand` entry carries `name`, `usage`, `summary` and `examples`.

The entries come from `MuesliCLI.specPayload()`. In this fork the list also holds `meetings search`. Running `muesli-cli` with no subcommand reaches `MuesliCLI.run()` and prints the same payload under the command name `muesli-cli`.

When a caller passes an argument that the parser rejects, `MuesliCLI.exit(withError:)` prints a failure envelope. Its `fix` field tells the caller to run `muesli-cli spec`, except for a rejection under `captures list`, `get`, `frames` or `zoom`, which prints an input error of its own.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 459: SpecCommand declares the `spec` command and emits the payload |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 350: CommandSpecPayload shapes the payload and its per-command entries |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `specPayloadIncludesCommands` checks that the payload names the command set and advertises every transcribe model |
| `native/muesli-native/tests/muesli-tests/muesli-history-skill-tests.swift` | Automated test | `registryAndCLIDiscoveryAgree` checks that the payload lists the skills and history commands |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/spec.md`
- Origin: fork-changed (global-search-terms-and-cli-search)

Related references:
- [info.md](info.md) - Reports the paths a command resolves
- [meetings-search.md](meetings-search.md) - Searches stored meetings by word
