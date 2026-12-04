---
title: "Muesli Fork: Pin, Patches and Repin"
description: "The upstream pin and the source patches behind muesli-app/, plus the commands that repin, build and install the fork."
trigger_phrases:
  - "muesli fork readme"
  - "muesli repin"
  - "muesli fork patches"
  - "muesli-app source pin"
---

# Fork

> The pin and the patches behind `muesli-app/`, plus the commands that show, repin, build and install it.

## 1. OVERVIEW

`fork/` holds the two things this repo keeps outside the upstream source. One is the pin that names a single release. The other is the patches that describe what this repo changes.

`muesli-app/` holds upstream source at that pin with every patch applied, so the app can be read and built from this repo alone. It carries no upstream history, because the tree is exported with `git archive` at the pinned tag.

`muesli-app/` is generated. A repin rebuilds it from the upstream tag plus the patches in `fork/patches/`, so a hand edit inside the tree is lost on the next repin. Edit a patch, never the tree. That rule is why the pin and the patches live outside the source.

Upstream ships under the MIT license, with an Apache-2.0 notice for the vendored FluidAudio code. Both files stay in `muesli-app/`.

---

## 2. KEY FILES

| File | What it holds |
| --- | --- |
| [`UPSTREAM.json`](./UPSTREAM.json) | The pin: `repository`, `tag`, `commit` and `pinned_on`. Today that is `v0.8.6` at commit `ecc2af265409168ea52c1eb10cc46403cd7212f6`, pinned on 2026-12-04. |
| [`patches/0001-auto-record-detected-meetings.patch`](./patches/0001-auto-record-detected-meetings.patch) | The one source change. A detected meeting starts recording at once on the platforms the config lists, instead of waiting for a click on the detection prompt. It touches `Models.swift`, `MuesliController.swift` and `ModelsTests.swift`. |
| [`settings.json`](./settings.json) | The settings the fork needs in Muesli's config, today `{"auto_record_detected_meeting_platforms": ["slack"]}`. `install` adds a key only when the config does not set it yet, and `build` and `install` check that the binary knows every key. |

Each patch is written with `git diff --full-index`, so a three-way apply can merge around upstream's own changes to the same files. A patch survives a repin in one of two ways. It applies cleanly, or the rehearsal stops and names the files that conflict.

The tree in `muesli-app/` matches the fork build it replaces byte for byte, across all 1,021 files. Upstream at `v0.8.6` carries no `.gitattributes` and no symlinks.

---

## 3. ENTRYPOINTS

Run every command from the system folder. All four live in one script.

```bash
bash scripts/fork.sh status
bash scripts/fork.sh repin latest
bash scripts/fork.sh repin v0.8.6 --no-test
bash scripts/fork.sh build
bash scripts/fork.sh install
```

**`status`** reads the pin, the newest upstream release tag and the installed app. It writes nothing. On this repo it prints:

```text
pin       v0.8.6 (ecc2af265409), 1 patch(es)
upstream  v0.8.6, up to date
```

An installed app adds an `installed` line with its version, its build kind (fork or upstream) and its team. A staged build adds a `staged` line. A pin that matches the newest release exits 0.

**`repin`** takes `latest` or a tag, plus an optional `--no-test`. `latest` resolves the newest `vX.Y.Z` release tag and skips preprod and alpha tags, because those carry a suffix.

The run rehearses outside the repo first, in `~/Library/Caches/muesli-fork/repin-<tag>/`. It shallow clones the target tag, fetches the old tag so the three-way merge has its blobs, applies each patch with `git apply --3way` and commits it, then refreshes each patch against the new tag. Only when every patch applies does it replace `muesli-app/`, copy the refreshed patches and update the pin. Then it runs `AppConfigTests`, unless `--no-test`.

`repin` refuses with exit 2 while `muesli-app/` or `fork/UPSTREAM.json` holds uncommitted changes. A dirty patch is allowed, because resolving a conflict means saving a new patch and rerunning. When the pin already matches the target, the run prints `Already pinned` with the tag and exits 0.

**`build`** builds from a copy at `~/Library/Caches/muesli-fork/src`. Upstream's scripts write into their own tree, and `muesli-app/` sits in a cloud-synced folder, so the copy keeps this repo clean. It builds the LocalVQE runtime there when it is missing and signs with the first "Apple Development" identity or `MUESLI_SIGN_IDENTITY`. The signed app is staged in `~/Library/Caches/muesli-fork/stage/`.

The check after a build covers five things: the deep signature, the bundle ID `com.muesli.app`, an empty `SUFeedURL`, a complete LocalVQE runtime and every fork setting known to the binary. No identity is hardcoded, because this repo is public.

**`install`** refuses while Muesli runs, because when to quit is the operator's call. It verifies the staged app, then writes two dated backups:

```text
~/Library/Application Support/muesli-fork/backups/Muesli-<stamp>.app
~/Library/Application Support/Muesli/config-backup-<stamp>.json
```

The stamp is the date and time of the install, to the minute. The install then replaces `/Applications/Muesli.app`, adds the fork settings the config does not set yet, launches the app and prints a one-line undo.

```bash
rm -rf '/Applications/Muesli.app' && ditto '<app-backup>' '/Applications/Muesli.app' && cp -p '<config-backup>' "$HOME/Library/Application Support/Muesli/config.json"
```

Three environment variables change where the work lands and who signs it.

| Variable | What it does |
| --- | --- |
| `MUESLI_FORK_CACHE` | Build cache, staging and rehearsals. Defaults to `~/Library/Caches/muesli-fork`. |
| `MUESLI_FORK_BACKUP_DIR` | App backups. Defaults to `~/Library/Application Support/muesli-fork/backups`. |
| `MUESLI_SIGN_IDENTITY` | The signing identity. Defaults to the first "Apple Development" identity. |

| Exit code | Meaning |
| --- | --- |
| `0` | Done, or already at the requested pin |
| `1` | A step failed: a patch conflict, a failed test, build or check |
| `2` | Refused before any change: bad usage, uncommitted work, Muesli running |

---

## 4. RESOLVING A REPIN CONFLICT

A conflict stops the run before this repo changes. `repin` names the conflicting files and prints the commands that save a resolved patch. It exits 1. The rehearsal tree stays on disk under `~/Library/Caches/muesli-fork/`, so the conflict markers are still there to open.

Fix the conflict markers in the files it named, save the patch with the command it printed, then rerun the same repin. The two printed commands look like this, with the paths filled in for a run to `v0.8.4`:

```bash
git -C "$HOME/Library/Caches/muesli-fork/repin-v0.8.4/src" add -A && git -C "$HOME/Library/Caches/muesli-fork/repin-v0.8.4/src" diff --cached --full-index HEAD > "fork/patches/0001-auto-record-detected-meetings.patch"
bash scripts/fork.sh repin v0.8.4
```

The first command stages the resolved files and writes the patch from the cache. The patch path it prints is the file in `fork/patches/`, so the saved patch is the one the rerun reads. Each patch that applies is committed during the rehearsal, so the diff against `HEAD` holds the resolved change alone.

The rerun starts from a clean clone of the target tag and applies the saved patch, which is why a saved patch may sit in the working tree. Nothing in this repo changes while the rehearsal fails, so the pin stays where it was.

On success the pin moves to the target commit, `muesli-app/` is rebuilt from it and the refreshed patches replace the ones in `fork/patches/`. The run then ends with the next steps it expects: build, then install with Muesli closed, then commit `muesli-app/` and `fork/`.

---

## 5. VALIDATION

```bash
bash -n scripts/fork.sh && shellcheck scripts/fork.sh
```

Expected output: none. Both checks pass on the script.

```bash
python3 -c "import json; json.load(open('fork/UPSTREAM.json')); json.load(open('fork/settings.json')); print('ok')"
```

Expected output: `ok`. Both pin files parse as JSON.

Two further checks need no installed app. `status` reads the pin, the newest release tag and the installed app. It exits 0. A rehearsal against an older tag in a copy of this repo reaches the conflict path and leaves this repo untouched.

---

## 6. UPKEEP

When upstream ships a release, run `repin latest`, then `build`, then quit Muesli and `install`, then commit. Start with `muesli-app/` and `fork/UPSTREAM.json` committed, because `repin` refuses on uncommitted changes there.

Upstream tracks a few files its own `.gitignore` lists, such as `CLAUDE.md` and `scripts/dev-test.sh`. A plain `git add` skips them. `repin` prints the ones it finds, so stage those with `git add -f`.

If upstream ships the auto-record setting itself (upstream issue 801), drop the patch and go back to the signed upstream app.

Keep `muesli-app/LICENSE` and `muesli-app/NOTICE` in place. They carry upstream's MIT terms and the Apache-2.0 notice for the vendored FluidAudio code.

---

## 7. RELATED

| Resource | What it is |
| --- | --- |
| [`../scripts/fork.sh`](../scripts/fork.sh) | The script behind all four commands, with its usage header and exit codes |
| [`../scripts/README.md`](../scripts/README.md) | The other scripts in this system |
| [`../references/system-map.md`](../references/system-map.md) | Where the fork sits in the system |
| [`../SKILL.md`](../SKILL.md) | When a session repins, builds or installs |
| [`../muesli-app/LICENSE`](../muesli-app/LICENSE) | Upstream's MIT license |
| [`../muesli-app/NOTICE`](../muesli-app/NOTICE) | The Apache-2.0 notice for the vendored FluidAudio code |
| [Muesli upstream](https://github.com/Muesli-HQ/muesli) | The source this fork pins |
