#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI FORK
# ───────────────────────────────────────────────────────────────
# Keeps the forked Muesli app in muesli-app/: upstream source at the tag
# pinned in muesli-app/fork/UPSTREAM.json, with every patch in
# muesli-app/fork/patches/ applied and every path in its "remove" list dropped.
# Edit a patch, never the tree: a repin rebuilds the tree from upstream plus
# the patches and carries only muesli-app/fork/ across, so any other hand edit
# inside muesli-app/ would be lost.
#
# Usage:
#   fork.sh status                        Pin, newest upstream release, installed app
#   fork.sh repin [latest|<tag>] [--no-test]
#                                         Move the pin; rehearsed outside the repo first,
#                                         so a patch conflict changes nothing here
#   fork.sh build                         Build and sign to the staging folder, then verify
#   fork.sh install                       Replace /Applications/Muesli.app with the staged
#                                         build, after dated backups. Muesli must be closed
#
# Environment:
#   MUESLI_FORK_CACHE       Build cache, staging and rehearsals (default ~/Library/Caches/muesli-fork)
#   MUESLI_FORK_BACKUP_DIR  App backups (default ~/Library/Application Support/muesli-fork/backups)
#   MUESLI_SIGN_IDENTITY    Signing identity (default: the first "Apple Development" identity)
#
# Exit Codes:
#   0 - Done, or already at the requested pin
#   1 - A step failed: a patch conflict, a failed test, build or check
#   2 - Refused before any change: bad usage, uncommitted work, Muesli running

set -euo pipefail

# ───────────────────────────────────────────────────────────────
# 1. CONFIGURATION
# ───────────────────────────────────────────────────────────────

SKILL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly SKILL_ROOT
readonly APP_SRC="${SKILL_ROOT}/muesli-app"
# The fork layer lives inside the app tree; upstream ships no fork/ folder of its own.
readonly FORK_DIR="${APP_SRC}/fork"
readonly PIN_FILE="${FORK_DIR}/UPSTREAM.json"
readonly PATCH_DIR="${FORK_DIR}/patches"
readonly SETTINGS_FILE="${FORK_DIR}/settings.json"
# One literal per patch, a literal only that patch adds: a built app proves its patches landed.
readonly MARKERS_FILE="${FORK_DIR}/markers.json"
readonly CACHE="${MUESLI_FORK_CACHE:-${HOME}/Library/Caches/muesli-fork}"
# Builds run from a copy in the cache: upstream's scripts write into their own
# tree (dist-native/, LocalVQE/lib/), and muesli-app/ sits in a synced folder.
readonly BUILD_SRC="${CACHE}/src"
readonly STAGE_DIR="${CACHE}/stage"
readonly STAGED_APP="${STAGE_DIR}/Muesli.app"
readonly BACKUP_DIR="${MUESLI_FORK_BACKUP_DIR:-${HOME}/Library/Application Support/muesli-fork/backups}"
readonly APP="/Applications/Muesli.app"
readonly SUPPORT="${HOME}/Library/Application Support/Muesli"
readonly CONFIG="${SUPPORT}/config.json"
readonly BUNDLE_ID="com.muesli.app"

# ───────────────────────────────────────────────────────────────
# 2. HELPERS
# ───────────────────────────────────────────────────────────────

die() {
  echo "fork.sh: $*" >&2
  exit 1
}

refuse() {
  echo "fork.sh: $*" >&2
  exit 2
}

pin_get() {
  python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "${PIN_FILE}" "$1"
}

latest_release_tag() {
  # Release tags only (vX.Y.Z); preprod and alpha tags carry a suffix.
  git ls-remote --tags --refs "$1" \
    | sed 's#.*refs/tags/##' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | sort -V | tail -1
}

patch_files() {
  find "${PATCH_DIR}" -maxdepth 1 -name '*.patch' | sort
}

remove_paths() {
  python3 -c '
import json, sys
for path in json.load(open(sys.argv[1])).get("remove", []):
    if path.startswith("/") or ".." in path.split("/") or path.split("/")[0] == "fork":
        sys.exit("unsafe remove path in UPSTREAM.json: " + path)
    print(path)
' "${PIN_FILE}"
}

sync_build_src() {
  mkdir -p "${BUILD_SRC}"
  # Protect the built LocalVQE runtime: it is not in the tree and takes minutes to rebuild.
  rsync -a --delete --filter='P native/MuesliNative/LocalVQE/lib/' --exclude=/fork/ "${APP_SRC}/" "${BUILD_SRC}/"
}

swap_tree() {
  local new="$1" dest="$2" aside="$3"
  # A missing new tree leaves the live one alone, before anything moves.
  [[ -d "${new}" ]] || return 1
  rm -rf "${aside}"
  if [[ -e "${dest}" ]]; then
    mv "${dest}" "${aside}"
  fi
  # The old tree waits at aside until the new one is in place, so a failed move can undo itself.
  if ! mv "${new}" "${dest}"; then
    rm -rf "${dest}"
    if [[ -e "${aside}" ]]; then
      mv "${aside}" "${dest}"
    fi
    return 1
  fi
}

# Suites the gate runs, one name per line. A patch that adds tests adds its suites here.
readonly TEST_FILTERS=(
  AppConfigTests
  AppConfigAppearanceTests
  MeetingSummaryBackendTests
  MeetingResummarizationPolicyTests
  MeetingTemplateResolutionTests
  MeetingHookRunnerTests
  MeetingHookIntegrationTests
  CustomWordDictionaryTests
  CustomWordMatcherTests
  DictionaryFileOperationsTests
  GlobalSearchTests
  GlobalSearchWorkerTests
  MuesliCLITests
  ForkQueryPlanTests
  CustomMeetingTemplateCodecTests
  MeetingTemplateFileOperationsTests
  MeetingTemplatesDefaultFallbackTests
  MeetingCandidateResolverTests
  MeetingNotificationControllerTests
  GoogleCalendarTests
  MeetingSummaryClientTests
  MeetingMarkdownAutoExporterTests
  MeetingSessionDiagnosticsTests
  TranscriptFormatterTests
  StreamingVadControllerTests
  MeetingChatRetrievalTests
  MeetingChatContextBudgetTests
  InsightsTests
  MeetingVocabularyTests
  TranscriptReconcilerTests
  MeetingRecordingTranscriberTests
  CustomWordMetadataTests
  DictionaryBrowserTests
  CustomWordCorpusTests
  MeetingVocabularyCorpusTests
  ComputerUseSettingsTests
  UpdateFailureGuidanceTests
  FeedbackCaptureTranscriptTests
  MeetingRecordingWriterTests
)

run_tests() {
  local filter
  filter="$(printf '%s|' "${TEST_FILTERS[@]}")"
  filter="${filter%|}"
  sync_build_src
  echo "== tests: ${filter}"
  swift test --package-path "${BUILD_SRC}/native/MuesliNative" \
    --scratch-path "${CACHE}/spm/test" --filter "${filter}"
}

muesli_running() {
  pgrep -f "${APP}/Contents/MacOS/Muesli" >/dev/null 2>&1
}

verify_markers() {
  local app="$1" file="$2" name marker found path entries
  [[ -f "${file}" ]] || die "missing ${file}"
  # Parse into a variable first: a failing parser behind a process substitution would
  # end the loop with no entry and let the check print ok over nothing.
  entries="$(python3 -c '
import json, sys
for name, marker in json.load(open(sys.argv[1])).items():
    print(name + "\t" + marker)
' "${file}")" || die "cannot read the marker map ${file}"
  [[ -n "${entries}" ]] || die "the marker map ${file} holds no entry, so no patch is proven"
  # Every entry counts, whether or not its patch sits in the folder: the app is the evidence.
  while IFS=$'\t' read -r name marker; do
    # A short literal is in the app with or without the patch, so it proves nothing.
    (( ${#marker} >= 16 )) || die "${name} has a marker under 16 bytes: ${marker}"
    found=0
    for path in "${app}/Contents/MacOS/"*; do
      [[ -f "${path}" ]] || continue
      # Read each file directly: piping strings into grep -q dies of SIGPIPE under pipefail.
      if grep -qaF -- "${marker}" "${path}"; then
        found=1
        break
      fi
    done
    (( found == 1 )) || die "${name} adds a marker that is in no file of ${app}/Contents/MacOS/: ${marker}"
  done <<< "${entries}"
}

verify_app() {
  local app="$1" feed bundle key
  codesign --verify --deep --strict "${app}" || die "signature check failed: ${app}"
  bundle="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${app}/Contents/Info.plist")"
  [[ "${bundle}" == "${BUNDLE_ID}" ]] || die "bundle ID is ${bundle}, expected ${BUNDLE_ID}"
  feed="$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "${app}/Contents/Info.plist" 2>/dev/null || true)"
  # An empty feed keeps Sparkle from starting, so no upstream release replaces the fork.
  [[ -z "${feed}" ]] || die "SUFeedURL is set (${feed}); an upstream update would replace the fork"
  # shellcheck source=/dev/null
  source "${BUILD_SRC}/scripts/localvqe_runtime.sh"
  muesli_localvqe_runtime_is_complete "${app}/Contents/MacOS" || die "LocalVQE runtime incomplete in ${app}"
  # Each setting the fork needs must be known to the binary, or the patch did not land.
  while IFS= read -r key; do
    # Read the binary directly: piping strings into grep -q dies of SIGPIPE under pipefail.
    grep -qaF -- "${key}" "${app}/Contents/MacOS/Muesli" || die "binary does not know setting ${key}"
  done < <(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))))' "${SETTINGS_FILE}")
  verify_markers "${app}" "${MARKERS_FILE}"
  echo "ok    ${app}: signature, ${BUNDLE_ID}, no update feed, LocalVQE, fork settings, fork markers"
}

# ───────────────────────────────────────────────────────────────
# 3. COMMANDS
# ───────────────────────────────────────────────────────────────

cmd_status() {
  local url tag latest version team kind
  url="$(pin_get repository)"
  tag="$(pin_get tag)"
  latest="$(latest_release_tag "${url}")"
  echo "pin       ${tag} ($(pin_get commit | cut -c1-12)), $(patch_files | wc -l | tr -d ' ') patch(es), $(remove_paths | wc -l | tr -d ' ') removed path(s)"
  if [[ -z "${latest}" ]]; then
    echo "upstream  unknown: could not list release tags (offline?)"
  elif [[ "${latest}" == "${tag}" ]]; then
    echo "upstream  ${latest}, up to date"
  else
    echo "upstream  ${latest} available: fork.sh repin latest"
  fi
  if [[ -d "${APP}" ]]; then
    version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${APP}/Contents/Info.plist")"
    team="$(codesign -dv "${APP}" 2>&1 | sed -n 's/^TeamIdentifier=//p')"
    kind="upstream"
    [[ -z "$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "${APP}/Contents/Info.plist" 2>/dev/null || true)" ]] && kind="fork"
    echo "installed ${version}, ${kind} build, team ${team}"
  fi
  [[ -d "${STAGED_APP}" ]] && echo "staged    ${STAGED_APP}"
  return 0
}

cmd_repin() {
  local target="${1:-latest}" no_test="${2:-}" url old_tag work src new_commit patch rev patch_drift dirty
  # A patch may be dirty: resolving a conflict means saving a new patch and rerunning.
  # A failed git call must stop the repin: its empty answer would read as a clean tree.
  dirty="$(git -C "${SKILL_ROOT}" status --porcelain -- muesli-app ':!muesli-app/fork/patches')" \
    || die "git status failed in ${SKILL_ROOT}"
  [[ -z "${dirty}" ]] \
    || refuse "uncommitted changes under muesli-app/. Commit them first; source changes belong in a patch."
  # The committed set is the expected set: a patch file added or dropped on disk would
  # rebuild muesli-app/ from a patch set that no commit explains. A changed patch is fine.
  patch_drift="$(git -C "${SKILL_ROOT}" ls-files --others --exclude-standard --deleted -- muesli-app/fork/patches)" \
    || die "git ls-files failed in ${SKILL_ROOT}"
  if [[ -n "${patch_drift}" ]]; then
    refuse "patch folder differs from the committed set:
${patch_drift//$'\n'/$'\n'  }"
  fi
  url="$(pin_get repository)"
  old_tag="$(pin_get tag)"
  [[ "${target}" == "latest" ]] && target="$(latest_release_tag "${url}")"
  [[ -n "${target}" ]] || die "no release tag found at ${url}"
  if [[ "${target}" == "${old_tag}" ]]; then
    echo "Already pinned to ${target}."
    return 0
  fi

  echo "== rehearsal: ${old_tag} -> ${target}, outside the repo"
  work="${CACHE}/repin-${target}"
  src="${work}/src"
  rm -rf "${work}"
  mkdir -p "${work}"
  git -c advice.detachedHead=false clone -q --depth 1 --branch "${target}" "${url}" "${src}" 2>/dev/null \
    || die "could not fetch ${target} from ${url}"
  # The old tag's blobs let a three-way apply merge around upstream's changes.
  git -C "${src}" fetch -q --depth 1 origin tag "${old_tag}"
  while IFS= read -r patch; do
    if ! git -C "${src}" apply --3way "${patch}"; then
      echo "Conflicting files, in ${src}:" >&2
      git -C "${src}" diff --name-only --diff-filter=U | sed 's/^/  /' >&2
      echo "Nothing in this repo changed. To resolve: fix the conflict markers in those files, then run" >&2
      echo "  git -C '${src}' add -A && git -C '${src}' diff --cached --full-index HEAD > '${patch}'" >&2
      echo "and rerun: fork.sh repin ${target}" >&2
      die "$(basename "${patch}") does not apply cleanly to ${target}"
    fi
    git -C "${src}" -c user.name=muesli-fork -c user.email=muesli-fork@localhost \
      commit -q -m "$(basename "${patch}" .patch)"
    rev="$(git -C "${src}" rev-parse HEAD)"
    # Refresh the patch against the new tag so its context lines stay current.
    git -C "${src}" diff --full-index "${rev}^" "${rev}" > "${work}/$(basename "${patch}")"
  done < <(patch_files)
  [[ ! -e "${src}/fork" ]] || die "upstream ${target} ships its own fork/ folder; move the fork layer before repinning"
  # Upstream files this repo does not carry, dropped again on every repin.
  local removed=0 path
  while IFS= read -r path; do
    [[ -n "${path}" ]] || continue
    if [[ -e "${src}/${path}" ]]; then
      git -C "${src}" rm -q -r -- "${path}"
      removed=$((removed + 1))
    fi
  done < <(remove_paths)
  if (( removed > 0 )); then
    git -C "${src}" -c user.name=muesli-fork -c user.email=muesli-fork@localhost commit -q -m "remove local paths"
  fi
  new_commit="$(git -C "${src}" rev-parse "${target}^{commit}")"

  echo "== apply: replace muesli-app/ and the pin"
  mkdir -p "${work}/tree"
  git -C "${src}" archive HEAD | tar -x -C "${work}/tree"
  # Carry the fork layer into the new tree, then swap the whole tree at once.
  cp -R "${FORK_DIR}" "${work}/tree/fork"
  cp "${work}"/*.patch "${work}/tree/fork/patches/"
  python3 - "${work}/tree/fork/UPSTREAM.json" "${target}" "${new_commit}" <<'PY'
import datetime, json, sys
path, tag, commit = sys.argv[1:4]
pin = json.load(open(path))
pin.update(tag=tag, commit=commit, pinned_on=datetime.date.today().isoformat())
open(path, "w").write(json.dumps(pin, indent=2) + "\n")
PY
  swap_tree "${work}/tree" "${APP_SRC}" "${work}/previous-tree" \
    || die "could not swap the new tree into muesli-app/"
  echo "Pinned ${old_tag} -> ${target} (${new_commit:0:12})."

  if [[ "${no_test}" != "--no-test" ]]; then
    run_tests || die "tests failed on ${target}. The repin is in the working tree: inspect it or discard it with git restore."
  fi
  echo "Next: fork.sh build, then fork.sh install with Muesli closed, then commit muesli-app/."
  # Upstream tracks a few files its own .gitignore lists; a plain git add skips them.
  local ignored
  ignored="$(git -C "${src}" ls-files | sed 's#^#muesli-app/#' \
    | git -C "${SKILL_ROOT}" check-ignore --no-index --stdin 2>/dev/null || true)"
  if [[ -n "${ignored}" ]]; then
    echo "Stage these with git add -f, or the commit leaves them out:"
    echo "  ${ignored//$'\n'/$'\n'  }"
  fi
}

cmd_build() {
  local identity libdir
  [[ -d "${APP_SRC}" ]] || refuse "muesli-app/ is missing"
  sync_build_src
  libdir="${BUILD_SRC}/native/MuesliNative/LocalVQE/lib"
  # shellcheck source=/dev/null
  source "${BUILD_SRC}/scripts/localvqe_runtime.sh"
  if ! muesli_localvqe_runtime_is_complete "${libdir}"; then
    echo "== LocalVQE runtime"
    LOCALVQE_REPO="${CACHE}/localvqe" MUESLI_LOCALVQE_LIB_DIR="${libdir}" "${BUILD_SRC}/scripts/build_localvqe.sh"
  fi
  identity="${MUESLI_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: .*\)"$/\1/p' | head -1)}"
  [[ -n "${identity}" ]] || refuse "no Apple Development signing identity found; set MUESLI_SIGN_IDENTITY"
  mkdir -p "${STAGE_DIR}"
  echo "== build: release, signed locally, to ${STAGE_DIR}"
  # Local signing keeps a stable identity, so macOS permission grants survive rebuilds.
  # The SwiftPM build path needs no xcodegen; it ships without Shortcuts metadata.
  MUESLI_INSTALL_DIR="${STAGE_DIR}" \
  MUESLI_USE_XCODE_BUILD=0 \
  MUESLI_SKIP_SIGN=1 \
  MUESLI_SIGN_IDENTITY="${identity}" \
  MUESLI_ENTITLEMENTS="${BUILD_SRC}/scripts/MuesliLocalOnly.entitlements" \
  MUESLI_LOCALVQE_LIB_DIR="${libdir}" \
  MUESLI_REQUIRE_LOCALVQE=1 \
  MUESLI_SPARKLE_FEED_URL="" \
  MUESLI_SWIFTPM_SCRATCH_PATH="${CACHE}/spm/release" \
    "${BUILD_SRC}/scripts/build_native_app.sh" release
  verify_app "${STAGED_APP}"
}

cmd_install() {
  local stamp app_backup config_backup
  [[ -d "${STAGED_APP}" ]] || refuse "no staged build at ${STAGED_APP}; run fork.sh build"
  muesli_running && refuse "Muesli is running. Quit it first; when to quit is the operator's call."
  verify_app "${STAGED_APP}"
  stamp="$(date +%Y-%m-%d-%H%M)"
  app_backup="${BACKUP_DIR}/Muesli-${stamp}.app"
  config_backup="${SUPPORT}/config-backup-${stamp}.json"
  mkdir -p "${BACKUP_DIR}"
  [[ -e "${app_backup}" || -e "${config_backup}" ]] && refuse "a backup for ${stamp} exists; wait a minute and rerun"
  cp -p "${CONFIG}" "${config_backup}"
  if [[ -d "${APP}" ]]; then
    ditto "${APP}" "${app_backup}"
  fi
  rm -rf "${APP}"
  ditto "${STAGED_APP}" "${APP}" || die "copy into ${APP} failed; restore ${app_backup}"
  codesign --verify --deep --strict "${APP}" || die "installed app fails its signature check; restore ${app_backup}"

  # Add the fork's settings where the config does not set them yet; never overwrite a choice.
  python3 - "${CONFIG}" "${SETTINGS_FILE}" <<'PY'
import json, re, sys
config_path, settings_path = sys.argv[1:3]
raw = open(config_path).read()
match = re.search(r'\n( +)"', raw)
config = json.loads(raw)
added = [k for k in json.load(open(settings_path)) if k not in config]
for key in added:
    config[key] = json.load(open(settings_path))[key]
if added:
    open(config_path, "w").write(json.dumps(config, indent=len(match.group(1)) if match else 2, ensure_ascii=False))
print("settings added: " + (", ".join(added) if added else "none, already set"))
PY

  open -a "${APP}"
  echo "Installed. Backups: ${app_backup} and ${config_backup}"
  echo "To undo: quit Muesli, then: rm -rf '${APP}' && ditto '${app_backup}' '${APP}' && cp -p '${config_backup}' '${CONFIG}'"
}

# ───────────────────────────────────────────────────────────────
# 4. MAIN
# ───────────────────────────────────────────────────────────────

main() {
  local command="${1:-}"
  [[ -f "${PIN_FILE}" ]] || refuse "missing ${PIN_FILE}"
  shift || true
  case "${command}" in
    status) cmd_status ;;
    repin) cmd_repin "$@" ;;
    build) cmd_build ;;
    install) cmd_install ;;
    *) refuse "usage: fork.sh status | repin [latest|<tag>] [--no-test] | build | install" ;;
  esac
}

main "$@"
