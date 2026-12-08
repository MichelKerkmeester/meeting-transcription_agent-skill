---
title: "scripts/fixtures: Application Termination Probe"
description: "Swift program that runs the AppKit termination reply path in its own process."
trigger_phrases:
  - "application termination probe"
  - "termination probe process"
  - "shutdown deadline reply"
version: 1.0.0.0
---

# scripts/fixtures: Application Termination Probe

---

## 1. OVERVIEW

`fixtures/` holds a Swift source file that builds as its own program. The header comment of `application-termination-probe.swift` gives the reason. A real AppKit termination loop cannot safely be exercised inside the test runner, so the probe runs in a separate process. A watchdog turns a deadlock into a failure.

The program creates a shared `NSApplication`, sets the activation policy to `.prohibited` and starts the run loop. In `applicationDidFinishLaunching` it either calls `NSApp.terminate(nil)` or calls `ApplicationTermination.request()`. In `applicationShouldTerminate` it returns `.terminateLater`, waits for `ShutdownDeadline` to answer and then replies on the sender.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `application-termination-probe.swift` | Declares the private `TerminationProbe` delegate and the `@main` struct `ApplicationTerminationProbe`. |

The `main()` entry of `ApplicationTerminationProbe` reads its flags from `CommandLine.arguments`. `--stuck` makes the simulated job sleep past the deadline. `--direct` takes the `NSApp.terminate(nil)` path instead of `ApplicationTermination.request()`.

The probe reports through exit codes. A deadline result that does not match the expected state calls `exit(3)`. The watchdog calls `exit(2)` when the process still runs after its fixed delay. The file imports `AppKit` only. `TerminationProbe` is private to it.

---

## 3. RELATED

- [scripts README](../README.md) is the README of the folder above this one.
- [architecture document](../../ARCHITECTURE.md) covers the app structure that the probe exercises.
- The test gate command lives in section 3 of the [fork README](../../fork/README.md).
