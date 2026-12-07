---
title: Code Conventions
description: The convention file of a Swift app fork, written for a model that converts one source file and sees this document alone.
---

# Code Conventions

---

## 1. OVERVIEW

You convert one source file of this Swift app fork. This document is all you see besides that file. It holds the header forms, the comment rules, the section dividers and the file naming rule.

Read the section that matches your file: Swift, Objective-C and C, shell or Python. Read section 7 before you delete a line and section 8 for a full example.

### The one hard rule

**No logic change.** A conversion changes comments, header lines and file names. It never changes what the code does.

The check is mechanical and it is the gate. For a `.swift`, `.m`, `.h` or `.c` file both versions are split into tokens. Line comments and block comments with nesting are dropped. Whitespace is no token, but the check keeps whether a gap or a line break stood between two tokens, because Swift reads `a +b` and `a + b` differently. So never add or remove the space between two code tokens. A string literal is one token with its exact bytes. That covers a multi-line string, a raw string with `#` and a string with interpolation as one opaque token. An extended regex literal `#/.../#` is one token, and so is a span that may be a bare regex literal `/.../`. A number is compared by its spelling, so `1_000` and `1000` differ. The two token lists must be equal.

| File | What must hold |
|------|----------------|
| `.swift`, `.m`, `.h`, `.c` | Token lists equal. String literals byte-identical |
| `.py` | `ast.dump` of both versions equal |
| `.sh` | The old file is a subsequence of the new one. Every inserted line is blank or starts with `#` |
| any other file | Byte-identical |

The tool prints one line per file that differs in logic. A file it cannot scan counts as one. When it compares two revisions its last line is `logic_changes=<n> files_checked=<m>` and it exits 0 only when `n` is 0.

If a comment edit would need a code change to compile, the edit is wrong. Put the line back and report the file.

### Verdict words

Every rule below carries the verdict it has in the rule table of this fork.

| Verdict | Meaning |
|---------|---------|
| Applies as written | The rule holds with no change for Swift |
| Applies, adapted | The rule holds in the form given here |
| Applies as an upper bound only | The rule can be undercut, it is never pushed up to |
| Does not apply | Do nothing for this rule |
| Left to the surface | The surface decides. No bulk edit |
| Already met | Nothing to do |

### What a conversion may write

1. The header. It is lines 1 to 3. In `Package.swift` it is lines 2 to 4.
2. A comment edit from your language section.
3. A numbered `// MARK:` line, in a file of 200 lines or more.
4. A file name, through the kebab rule of section 6.

Nothing else changes. A second pass over a converted file makes no change. That is the test of a correct edit.

---

## 2. SWIFT

A `.swift` file yields four edits at most: a header, comment edits, numbered `// MARK:` lines and a kebab file name. No declaration moves and no code token changes.

### The header

Every `.swift` file opens with three comment lines.

```
// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Matcher
// ───────────────────────────────────────────────────────────────
```

- Lines 1 and 3 are `// ` and 63 times the character `─` (U+2500). Copy them byte for byte. In shell and Python the rule line is `# ` and the same 63 characters.
- Line 2 is `// MODULE: ` and the name of the file.
- The header is lines 1 to 3.
- `Package.swift` keeps `// swift-tools-version...` as line 1. Its header is lines 2 to 4.
- Whatever stood at the top before, a license comment, a provenance line or an import, follows directly below the header, byte-identical. No blank line is added or removed.

### The name in the header

The name comes from the file stem alone. A PascalCase stem and a kebab-case stem give the same name, except for a word in capitals, which a kebab-case stem no longer shows. A file that `conversion/renames.json` lists therefore takes its name from its old stem. `ai-message.swift` was `AIMessage.swift` and gets `AI Message`, not `Ai Message`. `apply_mechanical.py --renames` reads the map. A file the map does not list takes its name from its own stem.

1. Split the stem at `+`. Convert each part alone and join the parts with ` + `.
2. In a part, split at `-`, at `_` and at the word borders of kebab rule lines 4, 5 and 8.
3. A word written in capitals in the stem stays in capitals: `CLI`, `LLM`, `ASR`. A brand word keeps its spelling: `ICloud`, `ChatGPT`, `CoreML`, `OpenAI`, `LiteRT`, `RoPE`, `IPhone`, `QoL`. Every other word gets a capital first letter and a lowercase rest.
4. Join the words with one space.

| Stem | Name |
|------|------|
| `CustomWordMatcher` | `Custom Word Matcher` |
| `custom-word-matcher` | `Custom Word Matcher` |
| `MuesliController+DictationFormatting` | `Muesli Controller + Dictation Formatting` |
| `muesli-cli-tests` | `Muesli Cli Tests` |

From a kebab stem a capital word cannot be recovered. `Muesli Cli Tests` is accepted.

### Section dividers

A file of 200 lines or more takes numbered ALL-CAPS dividers, one line each.

```
// MARK: - 1. IMPORTS
```

- The form is `// MARK: - ` then the number, a full stop, a space and the label in capitals.
- A code name in a label keeps its spelling, such as `// MARK: - 3. SETUP (indicatorHoverStyle)`. Every other word is in capitals.
- A brand word in a label is in capitals like the rest, such as `ICLOUD BRIDGE STATE`. The brand spelling applies to header names only.
- A label that names a type is written in capital words, not as the type name, such as `// MARK: - 2. MUESLI CONTROLLER EXTENSION`. An extension label reads `X EXTENSION`.
- The first divider of a file may stand directly below the header, above what stood at the top, such as `// MARK: - 1. IMPORTS`. The lines it labels stay byte-identical.
- Number from 1 in the order the file already has. The label names what follows.
- The 257 `// MARK:` lines of the app take this form.
- A divider labels the order the file already has. It never imposes an order. Moving a stored property, an enum case or an extension can change memberwise initializers, `CaseIterable` order and layout.
- A file under 200 lines keeps its `// MARK:` lines as they are. The count includes the three header lines, so a file of 199 lines before its header takes dividers.
- A file of 200 lines or more with no `// MARK:` line gets dividers for the groups it already has, such as imports, types and extensions. A divider goes above a group. No declaration moves to fit a label.
- A test source takes the header and the comment rules and no section dividers, whatever its length.
- No tool writes or checks a divider. You write them, and the logic check is their only gate.

### The comment rules

| Rule | Verdict | Swift form |
|------|---------|------------|
| WHY not WHAT | Applies as written | A comment that repeats the code is deleted. A reason is never invented |
| Capital first letter | Applies as written | 122 lines lack one. A comment that starts with an identifier or a directive is left alone |
| Comment on the line before | Applies as written | 336 trailing comments move up |
| No commented-out code | Applies as written | Deleted |
| No ephemeral pointers | Applies as written | 12 lines name an issue or a PR number. The number goes and the reason stays |
| Current behavior, not history | Applies as written | 94 candidate lines |
| Three comments per ten lines | Applies as an upper bound only | The app holds about 3 comment lines per 100. No comment is added to reach a count |
| Doc comment form | Left to the surface | 3,630 `///` lines stay. No doc comment is added in bulk |

**Only real comments count.** A `//` inside a string literal, a raw string, a multi-line string or a regex literal is not a comment. Leave it alone. A `// MARK:` line, a `///` line and a `//!` line are not plain line comments, so the capital rule and the placement rule do not reach them.

The checker names a missing or wrong header `header-missing`. It checks the form of the header and not the name in it. It counts three comment rules: `comment-lowercase`, `comment-trailing` and `comment-issue-id`. It prints `comment-history` as advice and does not count it. The counts of those four rules in the table are the totals of `convention_check.py muesli-app` before the conversion.

**Why, not what.** A comment that repeats the code is deleted, whole line. Never invent a reason. You may delete a comment and you may not write a new one.

**A capital first letter.** Every inline comment sentence starts with a capital letter. Only that first letter changes and the rest of the sentence is byte-identical. Leave the line alone when its first word is an identifier or a directive, because a capital would break it. The exemption list is exact:

- a first word that holds a digit, `_`, `.`, `(`, `:`, `=`, `/` or an inner capital, such as `camelCase`, `foo_bar`, `foo()` or `x.y`
- a code name: a subscript such as `scores[j]`, one of `nil`, `true`, `false` or `self`, a function or type the file declares, or a name the file calls without a receiver, such as `dlopen(` or `autoreleasepool {`. A variable name does not count, because so many of them are plain words
- a URL: `http`, `https` or `www.`
- one of the directives `swiftlint`, `swift-tools-version`, `sourcery`, `swiftformat`, `periphery`, `nolint`, `shellcheck`, `pylint`, `noqa`, `type:`, `fmt:`, `pragma` or `eslint`
- a line whose previous line is a plain line comment that does not end with `.`, `!`, `?` or `:`, so the two lines are one sentence

**Placement.** A comment sits on the line before the code it describes. A trailing comment moves to its own line directly above, at the indentation of the code line, with the spaces before the comment stripped. Do not move it when the code line sits inside a multi-line string or when the line above ends with a backslash. Do not move a comment that starts with a directive either, such as `// swiftlint:disable:this`, because a directive acts on the line it stands on. The checker does not count it.

**Pointers and history.** A comment never names an ephemeral tracking artifact. An issue number or a PR number goes and the reason stays. The check is `(#\d{2,}|\bPR \d+|\bissue \d+)`, without case. A comment describes what the code does now, never how it got there. The history words are `used to`, `previously`, `no longer`, `was changed`, `legacy` and `originally`. Rewrite the sentence in the present tense and keep the fact it carries.

**No commented-out code.** Delete it. Do not restore it and do not leave it for a later reader.

**Density.** Three comments per ten lines is an upper bound only. The app holds about 3 comment lines per 100. A conversion never adds a comment to reach a count. The only lines it adds are the header and, in a file of 200 lines or more, numbered `// MARK:` dividers.

**Doc comments and block comments.** A `///` comment is not a plain line comment. It keeps its text and its place. The 3,630 `///` lines stay and no doc comment is added in bulk. A `//!` line and a block comment are untouched too.

### Rules that do not reach a Swift file

| Rule | Verdict | Why |
|------|---------|-----|
| Universal section order | Does not apply as an order | The dividers label the order the file already has |
| Identifier naming | Does not apply | Swift already uses camelCase and PascalCase. A renamed identifier is an API change and `UPPER_SNAKE` constants are not Swift |
| Split a file past 500 lines | Does not apply | 134 Swift files pass 500 lines and 7 pass 3,000. A split moves `private` and `fileprivate` members, which changes an interface |
| Formatter and line length | Does not apply | Upstream configures no formatter. None is run |

### Folder and document rules

| Rule | Verdict | Form |
|------|---------|------|
| Tests under a `tests/` tree, no `__x__` folders | Already met | Both packages keep their tests under `tests/`. No such folder exists |
| README in every code folder | Applies as written | Every code folder holds one. 19 folders lack one |
| Architecture document | Applies, adapted | The template is for a skill package. Its eight fixed sections are used for `muesli-app/ARCHITECTURE.md` |

---

## 3. OBJECTIVE-C AND C

A `.m`, `.h` or `.c` file takes the Swift header, the same name rule and the same comment rules. It takes no section divider.

```
// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Bridge + Helpers
// ───────────────────────────────────────────────────────────────
```

- The header is lines 1 to 3.
- License and provenance lines follow directly below it, byte-identical.
- The name comes from the stem by the steps of section 2. `MuesliBridge+Helpers.m` gives `Muesli Bridge + Helpers`.
- Every comment rule of section 2 applies as written: why not what, a capital first letter, the line before, no commented-out code, no issue or PR number and current behavior only.
- No divider form is defined for these files. Do not add one.
- The logic check is the token check of section 1, the same one Swift takes. A comment may change and a string literal may not.

---

## 4. SHELL

The header of a shell script is three `#` lines below line 1.

```bash
#!/bin/bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: BUILD NATIVE APP
# ───────────────────────────────────────────────────────────────
```

- Line 1 never changes. The header is lines 2 to 4.
- A file whose line 1 does not start with `#` is skipped and reported as `skipped <path>: line 1 is code`.
- The name is the stem in capitals by the steps of section 2. `build_native_app.sh` gives `BUILD NATIVE APP`.
- Strict mode does not apply. Do not add `set -euo pipefail` and do not change the shebang. Either would change what 6 of the 41 scripts do.
- Dividers apply and take one `#` line in the numbered ALL-CAPS form: `# 1. IMPORTS`. No tool writes or checks them.
- An existing line of a shell script never changes, a comment line included. The logic comparison holds every shell line byte for byte, so the checker reads only the header of a shell file.
- A `#` comment line that you add is a plain line comment. The capital rule, the why rule, the no-commented-out-code rule, the no-pointer rule and the current-behavior rule apply to it as written.
- A trailing `#` comment is not moved. It is reported as `kept-trailing <path>:<line>`.
- The logic check is weaker here, so the header is the only risky edit. The old file must be a subsequence of the new one. Every inserted line is blank or starts with `#`, none sits inside a heredoc, none follows a line that ends with a backslash and line 1 is unchanged.

---

## 5. PYTHON

The header applies and the module docstring does not.

```python
#!/usr/bin/env python3
# ───────────────────────────────────────────────────────────────
# MODULE: Build Native App
# ───────────────────────────────────────────────────────────────
```

- The header sits after a shebang line and an encoding line when they are present, else it starts at line 1. It never sits inside or after the docstring.
- The name comes from the stem by the steps of section 2. `build_native_app.py` gives `Build Native App`.
- The docstring does not apply. Do not add one and do not edit one. A new docstring changes `__doc__`, which a script can print. The `ast` holds the string too, so the check fails.
- A `#` comment that is not the shebang is a plain line comment and takes the comment rules of section 2.
- A trailing `#` comment is not moved. It is reported as `kept-trailing <path>:<line>`, and the checker does not count it.
- The logic check is `ast.dump`, so a comment or a blank line may change and a string may not.

---

## 6. FILE NAMES

Every Swift file is renamed to kebab-case. The rule works on the stem and the `.swift` ending stays.

1. `main.swift` and `Package.swift` keep their names. The compiler treats `main.swift` as the entry point and SwiftPM looks for `Package.swift`.
2. A `+` splits the stem into parts. Each part is converted alone and the `+` stays. `MuesliController+DictationFormatting` becomes `muesli-controller+dictation-formatting`.
3. An underscore becomes a hyphen. `benchmark_dictation_startup` becomes `benchmark-dictation-startup`.
4. A run of capitals is one word. When a lowercase letter follows the run, its last capital starts the next word. `MuesliCLITests` becomes `muesli-cli-tests`, `AIActivityRow` becomes `ai-activity-row`, `MedASRFrontend` becomes `med-asr-frontend` and `LLM` becomes `llm`.
5. A capital after a lowercase letter or a digit starts a new word. `AppState` becomes `app-state` and `Qwen3AsrConfig` becomes `qwen3-asr-config`.
6. A digit never starts a word. It stays with the letters before it. `Nemotron35ModelStore` becomes `nemotron35-model-store` and `MuesliCleanupV2Prompt` becomes `muesli-cleanup-v2-prompt`.
7. Everything is lowercased. A stem of one word only changes case. `Models` becomes `models`.
8. Eight brand words stay whole. Before the stem is split, each is read as one word.

| Brand word | Becomes | Example |
|------------|---------|---------|
| `ICloud` | `icloud` | `ICloudSyncCallbackDeadlineTests` becomes `icloud-sync-callback-deadline-tests` |
| `ChatGPT` | `chatgpt` | `ChatGPTCodexTransportTests` becomes `chatgpt-codex-transport-tests` |
| `CoreML` | `coreml` | `BodhanCoreML` becomes `bodhan-coreml` |
| `OpenAI` | `openai` | `OpenAIAPISettings` becomes `openai-api-settings` |
| `LiteRT` | `litert` | `Gemma4LiteRTBackend` becomes `gemma4-litert-backend` |
| `RoPE` | `rope` | `Qwen3RoPE` becomes `qwen3-rope` |
| `IPhone` | `iphone` | `IPhoneBridgeCard` becomes `iphone-bridge-card` |
| `QoL` | `qol` | `QoLTests` becomes `qol-tests` |

Without the list those eight names come out as `i-cloud`, `chat-gpt`, `core-ml`, `open-aiapi`, `lite-rt`, `ro-pe`, `i-phone` and `qo-l`. The list is exact and matches by case. It stands as one constant in the order of the table. The renaming tool holds the same eight words. The header tool holds them too, in the same order, and a test holds the two lists equal.

A brand word that splits at its own word border is not on the list. `OpenRouterAuthManager` becomes `open-router-auth-manager` and `FluidAudio` keeps one word.

- The `.swift` ending stays. Type names do not change, because a renamed identifier is an API change.
- A new name must not collide. Two files in one folder may not share a name when case is ignored, two files in one SwiftPM target may not share a base name and a new name may not be one another tracked file already holds.
- A build file, a script or a test string that holds an old base name is rewritten as a whole word. The app holds 712 renames and 262 references.
- A rename that changes case only takes two steps on a case-insensitive disk.

### Folder names under `native/`

A folder under `native/` whose name holds a capital letter takes the same kebab rule. A folder name without a capital stays. `MuesliNative` becomes `muesli-native`, `Sources` becomes `sources`, `MuesliCore` becomes `muesli-core`, `Qwen3ASR` becomes `qwen3-asr` and `MedASR` becomes `med-asr`.

- Swift module, target, product and package names do not change. `MuesliCore` is still the module, and its folder is `sources/muesli-core`.
- A file keeps its name when its folder is renamed.
- A SwiftPM target names its folder with `path:` in `Package.swift`, because the folder no longer equals the target name. A local package is named by its folder in a product line, as in `package: "ai-elements-swift"`.
- A folder that ships inside a resource bundle is renamed too, and the code that looks it up by name follows.
- A path inside a built app bundle, such as `Contents/Resources`, is no folder of the tree and stays.
- `conversion/renames.json` holds one entry per renamed folder, beside the files. The app holds 36 renamed folders and 815 moved files.

---

## 7. WHAT IS NEVER TOUCHED

### Code

- No code token changes. Every identifier, symbol, literal, attribute and declaration body stays as it is. The token lists of the two versions must be equal.
- No declaration moves. A stored property, an enum case, an extension and a type keep their place. A move can change a memberwise initializer, `CaseIterable` order and layout.
- No identifier is renamed and no `UPPER_SNAKE` constant is introduced.
- A string literal keeps its exact bytes. That covers a multi-line string, a raw string with `#`, a string with interpolation and an extended regex literal `#/.../#`.

### Comments

- A `///` doc comment is kept. 3,630 lines. No doc comment is added in bulk.
- A `//!` comment and a block comment are kept.
- A license line and a provenance line are kept, byte-identical, directly below the header.
- An issue number or a PR number is removed while the reason stays. A reason is never invented.

### Files

- A file that is not `.swift`, `.m`, `.h`, `.c`, `.sh` or `.py` is not a conversion target. YAML and config files stay byte-identical.
- The folder `fork/` holds the fork's own tools and is no conversion target. The checker never walks into `fork/`, `.git/` or `.build/`.
- These excluded paths, the ones `exclusions.txt` holds, are skipped by the checker, by the mechanical tool, by the slice lister and by you. Their content never changes. The naming tool still renames them, because the rename covers every Swift file. They are 12 Swift files with 5,335 lines, vendored or ported with license lines, plus one generated file that upstream's CI diffs against its generator.
  - `native/muesli-native/sources/muesli-core/qwen3-asr/`
  - `native/muesli-native/sources/muesli-llm/`
  - `native/muesli-native/sources/gemma-audio-evaluation/`
  - `native/ai-elements-swift/sources/ai-elements-swift/ai-icon.swift`
  - `native/muesli-native/sources/muesli-native-app/whisper-preview-segment-seeker.swift`
- No formatter runs and no line is wrapped for length.
- No file is split, whatever its length.

---

## 8. WORKED EXAMPLE

One short Swift file, before and after. It takes no divider, because 200 lines is the threshold.

Before:

```swift
// SPDX-License-Identifier: MIT
// Ported from the upstream word list helper.

import Foundation

/// Scores a transcript against a custom word list.
struct CustomWordMatcher {

    // words that the user typed
    let words: [String]

    func score(_ transcript: String) -> Int {
        // return words.count
        // was changed to avoid a crash on empty input, see #4412
        var hits = 0
        for word in words {
            if transcript.contains(word) { hits += 1 }  // one hit per word
        }
        return hits
    }
}
```

After:

```swift
// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Matcher
// ───────────────────────────────────────────────────────────────
// SPDX-License-Identifier: MIT
// Ported from the upstream word list helper.

import Foundation

/// Scores a transcript against a custom word list.
struct CustomWordMatcher {

    // Words that the user typed
    let words: [String]

    func score(_ transcript: String) -> Int {
        // Avoids a crash on empty input
        var hits = 0
        for word in words {
            // One hit per word
            if transcript.contains(word) { hits += 1 }
        }
        return hits
    }
}
```

| Edit | Rule | What happened |
|------|------|---------------|
| Header inserted | Header, lines 1 to 3 | Three lines above the license. The license and the provenance line follow directly, byte-identical, with no blank line added |
| `// words that the user typed` | Capital first letter | `Words`. The comment states a fact the declaration does not, so it stays |
| `// return words.count` | No commented-out code | Deleted |
| `// was changed ... #4412` | No ephemeral pointer, current behavior | The number goes, the history phrase goes, the reason stays: `Avoids a crash on empty input` |
| `// one hit per word` | Comment on the line before, capital first letter | Moved above the `if` line at its indent and capitalized |
| `/// Scores a transcript ...` | Doc comment form | Untouched |
| `struct`, `words`, `score` | No declaration moves | Same place, same text |
| File name | Kebab rule line 5 | `CustomWordMatcher.swift` becomes `custom-word-matcher.swift`. Type names do not change |

The token check passes. Every code token sits in the same order and no string literal changed. A second pass over the after block writes nothing.
