---
title: "Scripts: Icon Generation and Source Audit"
description: "Standalone Python scripts that audit pinned Lucide artwork and generate the SwiftUI icon source for the AIElementsSwift target."
trigger_phrases:
  - "icon generation scripts"
  - "lucide icon audit"
  - "swiftui icon source"
version: 1.0.0.0
---

# Scripts: Icon Generation and Source Audit

---

## 1. OVERVIEW

`scripts/` holds the Python scripts that maintain the icon source of the `AIElementsSwift` target. `audit_chat_icons.py` reads local checkouts of the upstream chat components and of Lucide at pinned revisions and follows every Lucide icon import through the component sources and their local component dependencies. It copies missing artwork into `../upstream/lucide/` and writes the coverage manifest under `../upstream/`.

`generate_icons.py` reads the artwork in `../upstream/lucide/` and writes the generated Swift source into `../sources/ai-elements-swift/`, the target path the package manifest declares. The scripts run by hand. The package does not build or invoke them.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `audit_chat_icons.py` | Verifies the pinned revision of both checkouts, resolves Lucide imports from the upstream component sources, copies missing SVGs into `../upstream/lucide/` and writes the coverage manifest under `../upstream/` |
| `generate_icons.py` | Converts the checked-in SVGs into Swift `Path` calls and writes the generated icon source under `../sources/ai-elements-swift/` |

`audit_chat_icons.py` takes the AI Elements checkout and the Lucide checkout as arguments, as its usage line states. The script raises an assertion when a checkout is not at the pinned revision and raises `ValueError` when a component dependency does not resolve. The manifest records the pinned revisions, the audited component names and each source file with its resolved icons and artwork hashes.

`generate_icons.py` takes no arguments. It reads the SVGs in `../upstream/lucide/` and raises `ValueError` on an unsupported SVG element or path command. It rewrites the output only when the generated text differs from the file on disk. The generated source declares `AIIconName`, `AIIcon` and `LucideShape`.

---

## 3. RELATED

- [`ai-elements-swift`](../README.md) describes the package, its components and the icon API.
- [`ARCHITECTURE.md`](../../../ARCHITECTURE.md) holds the architecture document of the app.
- The [fork README](../../../fork/README.md) holds the build command and the test gate command in its section 3.
