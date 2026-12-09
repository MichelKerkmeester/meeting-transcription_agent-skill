#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: MUESLI FORK
# ───────────────────────────────────────────────────────────────
# Builds and installs the forked Muesli app. The folder muesli-app/ is the source of
# the fork and is edited directly. The file muesli-app/fork/UPSTREAM.json names the
# upstream release the tree was last merged with, and its "remove" list names the
# upstream paths the tree does not carry. The patch files were deleted and live in
# git history.
#
# Usage:
#   fork.sh status                        Base, newest upstream release, installed app
#   fork.sh repin                         Refuses with exit 2 because the tree is the source.
#                                         See muesli-app/fork/README.md section 4.
#   fork.sh build                         Build and sign to the staging folder, then verify
#   fork.sh install                       Replace /Applications/Muesli.app with the staged
#                                         build, after dated backups. Muesli must be closed
#
# Environment:
#   MUESLI_FORK_CACHE       Build cache and staging (default ~/Library/Caches/muesli-fork)
#   MUESLI_FORK_BACKUP_DIR  App backups (default ~/Library/Application Support/muesli-fork/backups)
#   MUESLI_SIGN_IDENTITY    Signing identity (default: the first "Apple Development" identity)
#
# Exit Codes:
#   0 - Done
#   1 - A step failed: a failed build or check
#   2 - Refused before any change: bad usage, a repin, Muesli running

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
readonly SETTINGS_FILE="${FORK_DIR}/settings.json"
# One literal per fork feature, a literal only that change adds: a built app proves each feature is in it.
readonly MARKERS_FILE="${FORK_DIR}/markers.json"
readonly CACHE="${MUESLI_FORK_CACHE:-${HOME}/Library/Caches/muesli-fork}"
# Builds run from a copy in the cache: upstream's scripts write into their own
# tree (dist-native/, local-vqe/lib/), and muesli-app/ sits in a synced folder.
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
  rsync -a --delete --filter='P native/muesli-native/local-vqe/lib/' --exclude=/fork/ "${APP_SRC}/" "${BUILD_SRC}/"
}

# Suites the gate runs, one name per line. A change that adds tests adds its suites here.
# A filter matches a suite by its type name. A test file that holds several suites needs one
# line per suite, because a kebab-case file name never matches a suite name.
readonly TEST_FILTERS=(
  AppConfigTests
  AppConfigAppearanceTests
  MeetingSummaryBackendTests
  MeetingResummarizationPolicyTests
  MeetingTemplateResolutionTests
  MeetingHookRunnerTests
  MeetingHookIntegrationTests
  CustomWordDictionaryTests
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
  JaroWinklerTests
  CustomWordMatcherApplyTests
  MeetingSummaryCapNoticeTests
  UpdateActionRoutingTests
  SidebarHitAreaTests
  SpeakerVoiceprintMatcherTests
  SpeakerIdentityStoreTests
  MeetingParticipantStoreTests
  SpeakerPrintAccumulatorTests
  SpeakerIdentitySettingsTests
  SpeakerIdentityCaptureTests
  SpeakerIdentityPrivacyTests
  SpeakerNameLayerTests
  SpeakerAssignmentServiceTests
  SpeakerBackfillAlignmentTests
  SpeakerSamplePlayerTests
  SpeakerThresholdCalibrationTests
  SpeakerNameSummaryInputTests
  SpeakerStopNamingTests
  SpeakerRetranscriptionRemapTests
  SpeakerRetranscriptionNamingTests
  SpeakerSampleRemovalTests
  SpeakerSampleRemovalMemoryOffTests
  SpeakerNameChatInputTests
  LiveProvisionalSpeakerNamesTests
  SpeakerForgetMergeTests
  SpeakerNameExportTests
  SpeakerNameCLITests
  SpeakerBackfillServiceTests
  SpeakerNameSurfaceTests
  PeopleViewModelTests
  PeopleSidebarOrderTests
  LiveSpeakerGrouperTests
  SystemChunkPurityTests
  LiveSpeakerNamingTests
  WindowAppearanceTests
  SpeakerViewRenderTests
  SpeakerStopSaveFailureTests
  SpeakerMergeRetranscriptionTests
  SpeakerDroppedNameRecordTests
  SpeakerRetranscriptionRecordTests
  SpeakerNameHistorySQLTests
  SpeakerNameCitationTests
  SpeakerBackfillReviewBusyTests
  SpeakerBackfillReviewStartTests
  SpeakerResumeLabelTests
  SpeakerMergeDroppedUndoTests
  SpeakerDroppedNameOptionTests
  SpeakerCitationSurfaceTests
  SpeakerCaptureConfirmedSampleTests
  SpeakerSourcesRefreshTests
  SpeakerResumeStopSummaryTests
  SpeakerNameHistoryBatchTests
  SpeakerChatExportThreadTests
  SpeakerReviewFixStoreTests
  SpeakerReviewFixViewTests
  SpeakerMergeConfirmUndoTests
  SpeakerSampleRemovalAtomicTests
  SpeakerResumeEmptyNotesTests
  SpeakerViewWiringTests
  SpeakerDetailWiringTests
  SpeakerStoreRuleTests
  SpeakerNamingRuleTests
  SpeakerPeoplePageTests
  SpeakerMeetingViewTests
  SpeakerBackfillWriteTests
  SpeakerPlaybackExportTests
)

run_tests() {
  local filter
  filter="$(printf '%s|' "${TEST_FILTERS[@]}")"
  filter="${filter%|}"
  sync_build_src
  echo "== tests: ${filter}"
  swift test --package-path "${BUILD_SRC}/native/muesli-native" \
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
  [[ -n "${entries}" ]] || die "the marker map ${file} holds no entry, so no fork feature is proven"
  # The built app is the evidence for each fork feature.
  while IFS=$'\t' read -r name marker; do
    # A short literal is in the app with or without the fork feature, so it proves nothing.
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
    (( found == 1 )) || die "fork feature ${name} has a marker that is in no file of ${app}/Contents/MacOS/: ${marker}"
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
  local url tag latest version team kind markers
  url="$(pin_get repository)"
  tag="$(pin_get tag)"
  latest="$(latest_release_tag "${url}")"
  # Count in an assignment: a failure inside the echo would print a blank count and exit 0.
  markers="$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "${MARKERS_FILE}" 2>/dev/null)" \
    || die "cannot read the marker map ${MARKERS_FILE}"
  echo "base      ${tag} ($(pin_get commit | cut -c1-12)), tree is the source, ${markers} fork feature marker(s), $(remove_paths | wc -l | tr -d ' ') removed path(s)"
  if [[ -z "${latest}" ]]; then
    echo "upstream  unknown: could not list release tags (offline?)"
  elif [[ "${latest}" == "${tag}" ]]; then
    echo "upstream  ${latest}, up to date"
  else
    echo "upstream  ${latest} available: see muesli-app/fork/README.md section 4"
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
  refuse "the tree is the source of the fork. Rebuilding it from upstream and the patches would delete every change made since. To take an upstream release, see muesli-app/fork/README.md section 4."
}

cmd_build() {
  local identity libdir
  [[ -d "${APP_SRC}" ]] || refuse "muesli-app/ is missing"
  sync_build_src
  libdir="${BUILD_SRC}/native/muesli-native/local-vqe/lib"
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
    *) refuse "usage: fork.sh status | repin | build | install" ;;
  esac
}

main "$@"
