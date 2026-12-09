---
title: "Conversion Tools: Source to Written Conventions"
description: "Eight Python tools: five convert the source of a Swift app fork to written code conventions without changing logic, one checks the feature catalog against the source, one checks the manual testing playbook against the catalog and one merges an upstream release into the fork."
trigger_phrases:
  - "conversion tools"
  - "logic diff"
  - "convention check"
  - "mechanical layer"
  - "kebab names"
  - "work slices"
  - "upstream merge"
version: 1.0.0.0
---

# Conversion Tools: Source to Written Conventions

---

## 1. OVERVIEW

`muesli-app/fork/conversion/` holds eight Python tools. Five convert the source of a Swift app fork to written code conventions without changing logic. Three convert nothing. `check_catalog_anchors.py` checks that the feature catalog names files, lines and symbols the source holds. `check_playbook_scenarios.py` checks that the manual testing playbook has one well-formed scenario for every catalog entry. `upstream_merge.py` merges an upstream release into the renamed and converted tree, and `fork.sh repin` runs it. Each tool runs on its own from the command line. The tools that read comments each carry their own small tokenizer.

`exclusions.txt` holds the paths that `convention_check.py`, `apply_mechanical.py` and `plan_slices.py list` leave out. `kebab_names.py` does not read that list: it renames the excluded Swift files too and leaves their content alone. It holds the kebab rule as one constant. `apply_mechanical.py` holds the same eight brand words in the same order for the header name. A tool that runs with `python3 -I` cannot import its neighbour, so a test holds the two lists equal. Every tool runs with `python3 -I` from the repository root.

---

## 2. KEY FILES

| File | Role |
|---|---|
| `logic_diff.py` | Compares two revisions or two folders and lists the files whose logic differs. |
| `convention_check.py` | Counts header and comment violations and exits nonzero on any. |
| `apply_mechanical.py` | Inserts file headers, capitalizes comment sentences and moves trailing comments. |
| `plan_slices.py` | Lists tracked paths, packs them into line bounded slices and verifies a plan. |
| `kebab_names.py` | Converts Swift file names to kebab case, audits the rename map and applies it. |
| `check_catalog_anchors.py` | Checks that each feature catalog entry names files, lines and symbols the tree holds. |
| `check_playbook_scenarios.py` | Checks that the manual testing playbook holds one well-formed scenario per catalog entry. |
| `upstream_merge.py` | Merges an upstream release into the tree file by file and checks that no file lost an upstream change. |
| `test_logic_diff.py` | Unit tests for `logic_diff.py`, built with `unittest`. |
| `test_convention_check.py` | Unit tests for `convention_check.py`, built with `unittest`. |
| `test_apply_mechanical.py` | Unit tests for `apply_mechanical.py`, built with `unittest`. |
| `test_plan_slices.py` | Unit tests for `plan_slices.py`, built with `unittest`. |
| `test_kebab_names.py` | Unit tests for `kebab_names.py`, built with `unittest`. |
| `test_check_catalog_anchors.py` | Unit tests for `check_catalog_anchors.py`, built with `unittest`. |
| `test_check_playbook_scenarios.py` | Unit tests for `check_playbook_scenarios.py`, built with `unittest`. |
| `test_upstream_merge.py` | Unit tests for `upstream_merge.py`, built with `unittest` on synthetic git repositories. |
| `exclusions.txt` | Paths that the checker, the mechanical pass and the slice lister leave out. |
| `testdata/` | Holds three shell samples and a list of Swift paths that six tests read. |

---

## 3. HOW THE TOOLS WORK TOGETHER

A pass over a slice of files starts with `plan_slices.py`. `list` prints the tracked paths that match the globs and leaves out the entries in `exclusions.txt`. `slices` packs the list into numbered slices under `--max-lines` and assigns the executors round robin. `verify` proves that every file sits in exactly one slice.

Each slice then goes through the edit tools. `apply_mechanical.py` takes the slice file list and inserts headers and normalizes comments. With `--renames` it reads the header name of a renamed file from its old stem. `convention_check.py` takes the same list through `--scope` and reports the remaining violations. `logic_diff.py` brackets the pass. A first folder run with `--write` saves the list of files whose logic differs. A later run with `--expect` compares the new list with the saved one and ends with `delta=same files=<n>` when the edit changed no logic. In repository mode the check runs between the base and the head or the worktree and ends with `logic_changes=<n> files_checked=<m>`.

The file name track is separate. `kebab_names.py map` builds the rename map. `check` audits it, `refs` finds old names, `rewrite` updates the listed files and `apply` runs `git mv` for each entry. `dangling` reports Swift file names that a build file, a script or a test string mentions and that do not exist.

The rename map also holds folders. Since the folders under `native/` have kebab-case names, `renames.json` has an entry for every tracked file under `native/` and one for each renamed folder. `refs` and `rewrite` read only the entries of Swift files whose base name changes, so a folder entry never turns a module name such as `MuesliCore` into a folder name. `check` and `apply` are for a fresh map of files and are not run on `renames.json` again. The target and test source checks compare the folder names `sources`, `tests` and `test` without case. One limit follows from the folder entries. `logic_diff.py` accepts a string that differs only by a mapped name, so it does not see a string that changes from a folder name to its kebab-case form, such as `"MedASR"` to `"med-asr"`. A change of that kind needs its own proof. The folder rename gave that proof by rebuilding each rewritten file from its old version with the path rule and a hand list, and comparing the result with the file.

---

## 4. USAGE

All commands run from the repository root with `python3 -I`. Each block gives the exact command lines. The last output line follows the block.

**`logic_diff.py`**

```bash
python3 -I muesli-app/fork/conversion/logic_diff.py --repo <git folder> --base <rev> --head <rev> [--renames <json>]
python3 -I muesli-app/fork/conversion/logic_diff.py --repo <git folder> --base <rev> --worktree [--renames <json>]
python3 -I muesli-app/fork/conversion/logic_diff.py --repo <git folder> --base <rev> --worktree --path muesli-app/native --path muesli-app/scripts
python3 -I muesli-app/fork/conversion/logic_diff.py --old-dir <folder> --new-dir <folder> [--renames <json>] [--write <file>]
python3 -I muesli-app/fork/conversion/logic_diff.py --old-dir <folder> --new-dir <folder> [--renames <json>] --expect <file>
```

The last line is `logic_changes=<n> files_checked=<m>` in repository mode. Folder mode prints the paths alone and no totals line. In folder mode with `--expect` the last line is `delta=same files=<n>` or `delta=changed`.

It prints one line per file that differs in logic. A file that cannot be scanned, such as one with an unterminated string, counts as a logic change and its reason goes to stderr. The comparison rule depends on the suffix.

- `.swift`, `.m`, `.h` and `.c`: both versions are split into tokens. Line comments and block comments with nesting are dropped. Whitespace is no token, but each token records whether a gap or a line break stood in front of it, so `x=1` and `x = 1` differ while `x = 1` and `x  =  1` do not. Swift reads `a +b` and `a + b` differently, which is why the gap counts. A string literal is one token with its exact bytes. An extended regex literal `#/.../#` is one token. In Swift a span that may be a bare regex literal `/.../` is one token too, so an edit inside it is always seen. A number is compared by its spelling, so `1_000` and `1000` differ. The token lists must be equal.
- `.py`: `ast.dump` of both versions must be equal.
- `.sh`: the old file must be a subsequence of the new one. Every inserted line is blank or starts with `#`, none sits inside a heredoc, none follows a line that ends with a backslash and line 1 is unchanged.
- Any other file must be byte-identical.

`--renames` maps old paths to new ones. A renamed file is compared with its old path. A string literal, a comment, a shell line or a Python string that differs only by a mapped file name is accepted in every language. In repository mode, `--path <folder>` limits the compared files to that folder and may be given more than once.

Folder mode compares every code file of the old folder with its counterpart in the new one. The counterpart is found through the rename map. It ignores `fork/`, `.git/` and the paths of the `remove` list in `UPSTREAM.json`, which it looks for in the root and in the `fork/` folder of the new folder and then of the old one. It prints the old path of each file whose logic differs, `only-old <path>` and `only-new <path>`.

**`convention_check.py`**

```bash
python3 -I muesli-app/fork/conversion/convention_check.py <root>
python3 -I muesli-app/fork/conversion/convention_check.py <root> --scope <file list>
python3 -I muesli-app/fork/conversion/convention_check.py <root> --scope <file list> --verbose
```

The last line is `violations=<n>`.

Only real comments count. A `//` inside a string literal, a raw string, a multi-line string or a regex literal is not a comment. The rules are `header-missing`, `comment-lowercase`, `comment-trailing` and `comment-issue-id`. `comment-history` is printed as advice and is not counted. An exempt comment starts with an identifier, a URL or a directive. It can also continue a sentence from the line above. A trailing comment that starts with a directive, such as `// swiftlint:disable:this`, is not counted as `comment-trailing`. A trailing `#` comment in a Python file is not counted either, because the mechanical tool keeps it in place. `--verbose` prints `<path>:<line>: <rule>` before the totals.

Without `--scope` the tool walks `<root>` and takes `.swift`, `.m`, `.h`, `.c`, `.sh` and `.py` files, never under `.git/`, `.build/` or `fork/`. Paths in `exclusions.txt` are skipped. A shell file is checked for its header only. A shell file whose line 1 does not start with `#` is reported as `skipped <path>: line 1 is code`.

**`apply_mechanical.py`**

```bash
python3 -I muesli-app/fork/conversion/apply_mechanical.py --repo <folder> --files <file list>
python3 -I muesli-app/fork/conversion/apply_mechanical.py --repo <folder> --files <file list> --renames muesli-app/fork/conversion/renames.json
python3 -I muesli-app/fork/conversion/apply_mechanical.py --repo <folder> --files <file list> --renames muesli-app/fork/conversion/renames.json --dry-run
```

The last line is `changed=<n> headers=<n> capitalized=<n> moved=<n> skipped=<n>`.

It inserts the header with a name derived from the file name and prints `header <path>: <name>` for each header it inserts. It capitalizes the first letter of a comment sentence unless the comment starts with an identifier, a code name of the same file, a directive or a URL. A code name is a subscript, `nil`, `true`, `false`, `self`, a function or type the file declares or a name it calls without a receiver. `convention_check.py` exempts the same words. It moves a trailing comment to its own line above at the same indent. It never touches a string. It keeps a trailing comment in place when the code line is inside a multi-line string, when the line above ends with a backslash, when the comment holds an issue id, when it starts with a directive or when the file is Python. It reports that as `kept-trailing <path>:<line>`. A shell file gets the header and nothing else. A shell file whose line 1 does not start with `#` is skipped and reported as `skipped <path>: line 1 is code`. It skips excluded paths. A listed path that leaves `--repo` stops the run with exit 2 before any file is written. A second run changes nothing. `--dry-run` prints the same lines and writes nothing.

`--renames <json>` takes a map from old path to new path, the one `kebab_names.py map` writes. A file the map lists as a new path takes its header name from the old stem. A kebab-case stem has lost its capitals, so `ai-message.swift` alone gives `Ai Message`. With the map it gives `AI Message`, from `AIMessage`. A file the map does not list takes its name from its own stem. The map is written from the app folder, so a listed path is tried whole and then from `native/` or `scripts/` on. A map that cannot be read, or that is no JSON object of strings, stops the run with exit 2 before any file is written.

**`plan_slices.py`**

```bash
python3 -I muesli-app/fork/conversion/plan_slices.py list <root> <glob>...
python3 -I muesli-app/fork/conversion/plan_slices.py slices <file list> --max-lines <n> --executors vibe,go [--root <root>]
python3 -I muesli-app/fork/conversion/plan_slices.py verify <slices> <file list>
```

The last line of `verify` is `slices-ok` when every file sits in exactly one slice. Otherwise the command prints one line per problem. `verify` reads the paths of each row only. It does not check the executor or the line total. `slices` and `verify` exit 2 on a file list that holds no path.

`list` prints one in scope path per line, sorted. A glob follows `fnmatch` rules, except that `*`, `?` and `[...]` never match a folder separator. `**` alone matches across folders. `slices` prints one row per slice with the id, executor, line total and paths. The identifiers run from `s001` upward and the executors are assigned round robin.

**`kebab_names.py`**

```bash
python3 -I muesli-app/fork/conversion/kebab_names.py name <stem>
python3 -I muesli-app/fork/conversion/kebab_names.py map <root>
python3 -I muesli-app/fork/conversion/kebab_names.py check <map> <root>
python3 -I muesli-app/fork/conversion/kebab_names.py refs <map> <root>
python3 -I muesli-app/fork/conversion/kebab_names.py dangling <root>
python3 -I muesli-app/fork/conversion/kebab_names.py rewrite <map> <file list>
python3 -I muesli-app/fork/conversion/kebab_names.py apply <map> <root>
```

The last line of `check` is `renames=<n> collisions=<n> case-only=<n>`. The last line of `dangling` is `dangling=<n>`. The last line of `rewrite` is `rewritten=<n> replacements=<n>`. The last line of `apply` is `applied=<n>`.

`name` prints the kebab-case stem. For example, `name MuesliController+DictationFormatting` prints `muesli-controller+dictation-formatting`. A `+` splits the stem into parts and stays. An underscore becomes a hyphen. A run of capitals is one word. A capital after a lowercase letter or a digit starts a new word. A digit stays with the letters before it. The eight brand words `ICloud`, `ChatGPT`, `CoreML`, `OpenAI`, `LiteRT`, `RoPE`, `IPhone` and `QoL` stay whole. `main.swift` and `Package.swift` keep their names.

`map` prints a JSON object from old path to new path for every tracked Swift file but `main.swift` and `Package.swift`. `check` counts two files that would share a name in one folder when case is ignored, two that would share a base name in one SwiftPM target, a new name that another tracked file holds and a new name that an untracked file on disk holds. `refs` prints every path and line that holds an old base name, as `<path>:<line>`. `rewrite` replaces each old base name with the new one as a whole word and keeps every line ending. It takes its paths as given and has no root to hold them to, so the caller owns the list. `apply` runs `git mv` for each entry, in two steps for a rename that changes case only. It refuses with exit 2 before the first move when an untracked file holds a new name.

**`check_catalog_anchors.py`**

```bash
python3 -I muesli-app/fork/conversion/check_catalog_anchors.py --catalog muesli-app/feature-catalog --root muesli-app
python3 -I muesli-app/fork/conversion/check_catalog_anchors.py --catalog muesli-app/feature-catalog --root muesli-app --inventory <tsv> --features <tsv>
```

The last line is `entries=<n> anchors=<n> violations=<n>`.

It prints one line per finding before the totals. It checks that every source and test path of an entry exists under `--root`, that each `line <n>: <symbol>` anchor names a symbol the file holds on that line, that the origin line is `upstream` or names a fork feature, and that every link of `feature-catalog.md` reaches an entry. `--inventory` takes a table with the columns `category` and `name` and reports each row without an entry and each entry without a row. `--features` takes the fork feature table and reports a fork feature that no entry names. Run it after a change to the source, because a changed file moves lines. It never writes a file.

**`check_playbook_scenarios.py`**

```bash
python3 -I muesli-app/fork/conversion/check_playbook_scenarios.py --playbook muesli-app/manual-testing-playbook --catalog muesli-app/feature-catalog
```

The last line is `scenarios=<n> entries=<n> violations=<n>`.

It prints one line per finding before the totals. It pairs every catalog entry with one scenario in the same folder and file name, and reports an entry without a scenario, a scenario without an entry, two scenarios with one id and a gap in the ids. In each scenario it checks the five sections in order, a known `Needs:` value, a preconditions list, the required fields, at least one numbered step, a `FAIL when` sentence, the link back to its catalog entry, an undo line and every relative link. It also reports an email address, a key, a home folder path, a banned word or a leftover placeholder. Run it after a change to the playbook or the catalog. It never writes a file.

**`upstream_merge.py`**

```bash
python3 -I muesli-app/fork/conversion/upstream_merge.py --upstream <git folder> --base <ref> --target <ref> --tree <folder> --renames <json> --report <file>
python3 -I muesli-app/fork/conversion/upstream_merge.py fidelity --expected <delta file> --actual <delta file> --report <file>
```

The last line of a merge is `merged=<n> conflicts=<n> added=<n> deleted=<n> renamed=<n> skipped=<n>`. The last line of `fidelity` is `fidelity=ok left=<n>` or `fidelity=failed lost=<n>`.

`bash scripts/fork.sh repin` runs both on a copy of the tree. Run it by hand only on a copy too, because it writes into `--tree` and rewrites `--renames`. It takes each path that changed between `--base` and `--target` and finds the file here through the rename map. A changed file is merged with `git merge-file`. An added file gets the name the file rules give it here and a map entry. A deleted file is removed when the fork did not change its logic. A renamed file moves and is then merged. Before a text file is merged, upstream's paths into folders under `native/` get the names those folders have here, while license and notice files stay as they are. Paths under `fork/` and paths of the `remove` list are skipped.

The report holds one tab separated record per line. `conflict` names the kind, the upstream path, the tree path and the hunk count. The kind `merge` leaves markers in the file. The kinds `exists`, `changed-here`, `binary`, `missing` and `type` write nothing for the file. `added` and `rewrite` name the files the next steps of `repin` give a header and the tree's file names. `renamed` names an upstream rename. `folder-name` names a file that still holds a capitalized folder name next to a slash.

`fidelity` takes the delta list from before the update and the one from after it. A line of the new list that is neither in the old list nor part of a conflict is printed as `lost`: an upstream change was dropped or mangled there. A line of the old list that is gone is printed as `left` and does not fail the check. It judges whole files, so it cannot see a lost change inside a file the fork had already changed.

---

## 5. EXIT CODES

| Tool | 0 | 1 | 2 |
|---|---|---|---|
| `logic_diff.py` | No logic change. A `--write` run returns 0 only when its list is empty. | One or more logic changes. A file that cannot be scanned counts as one. `--expect` returns 1 on `delta=changed`. | An input cannot be read: a revision, a folder, a rename map or a file. |
| `convention_check.py` | `violations=0`. | One or more violations. A root or scope file that cannot be used also returns 1. | A scope list that is empty or names a path that is no file under the root. |
| `apply_mechanical.py` | Every listed file was processed. | A listed file cannot be read or written. | Bad input, a missing repo folder, a listed path outside the repo folder, an unreadable file list, an unreadable `exclusions.txt` or a rename map that cannot be used. |
| `plan_slices.py` | The command finished. | `verify` found a missing, duplicate, unknown or bad row. | An input cannot be used. A file list holds no path. |
| `kebab_names.py` | The command finished. | `check` counted a collision or `dangling` found a missing name. | An input cannot be used. `apply` found an untracked file at a new name. |
| `check_catalog_anchors.py` | `violations=0`. | One or more findings. | The catalog or root is no folder, or the inventory or feature table cannot be read or lacks its columns. |
| `check_playbook_scenarios.py` | `violations=0`. | One or more findings. | The playbook or catalog is no folder, or an argument is missing. |
| `upstream_merge.py` | A merge with no conflict, or `fidelity=ok`. | A merge with one or more conflicts, or `fidelity=failed`. | An argument is missing, an input cannot be used or a write failed. Inputs are checked before the first write. |

---

## 6. TESTS

Run from the repository root.

```bash
python3 -I -m unittest discover -s muesli-app/fork/conversion -p "test_*.py"
```

The tests are named `test_<tool>.py`, use `unittest` and build their inputs in a temporary folder. A test never reads a file outside its own folder, `testdata/` and the temporary folder. The discovery pattern reads every test module in the folder.

---

## 7. WHAT THE TOOLS NEVER DO

- The five conversion tools never change program logic. A header, a comment or a file name is the only kind of edit. `upstream_merge.py` brings upstream's changes into the tree it is given, logic included.
- They never use the network.
- They never import a package outside the Python standard library.
- `apply_mechanical.py` never touches a string, a block comment, a `///` comment, a `// MARK:` line, an issue id or a code token. It never removes a comment.
- `convention_check.py`, `plan_slices.py`, `check_catalog_anchors.py` and `check_playbook_scenarios.py` never write a file.
- `logic_diff.py` writes no file except the list given to `--write`.
- `kebab_names.py` never renames `main.swift` or `Package.swift`.
- `kebab_names.py rewrite` replaces a whole base name and never a partial name.
- The checker, the mechanical pass and the slice lister leave out the paths in `exclusions.txt`.
