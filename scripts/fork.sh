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
#   fork.sh repin [latest|<tag>] [--no-test] [--resume]
#                                         Merge an upstream release into the tree in a
#                                         rehearsal outside this repo, so a conflict changes
#                                         nothing here. --resume continues a rehearsal whose
#                                         conflict markers are resolved.
#   fork.sh build                         Build and sign to the staging folder, then verify
#   fork.sh install                       Replace /Applications/Muesli.app with the staged
#                                         build, after dated backups. Muesli must be closed
#
# Environment:
#   MUESLI_FORK_CACHE       Build cache, staging and repin rehearsals (default ~/Library/Caches/muesli-fork)
#   MUESLI_FORK_BACKUP_DIR  App backups (default ~/Library/Application Support/muesli-fork/backups)
#   MUESLI_SIGN_IDENTITY    Signing identity (default: the first "Apple Development" identity)
#
# Exit Codes:
#   0 - Done, or already at the target
#   1 - A step failed: a conflict, a failed check, test or build
#   2 - Refused before any change: bad usage, uncommitted work, no rehearsal to resume,
#       markers left, Muesli running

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
readonly LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Versions/Current/Frameworks/LaunchServices.framework/Versions/Current/Support/lsregister"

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

print_unmarked() {
  local list
  list="$(awk -F'\t' '$1 == "conflict" && $2 != "merge" { print "  " $2 "  " $4 }' "$1/report.txt")" \
    || die "cannot read the conflict records of $1/report.txt"
  [[ -n "${list}" ]] || return 0
  echo "These conflicts left no marker, and nothing was written for them. Make each change by hand in $1/tree, or leave the file as it is there:"
  printf '%s\n' "${list}"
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
  SpeakerRosterTests
  SpeakerReviewStoreReadTests
  SpeakerCLIReadTests
  SpeakerCLIWriteTests
  SpeakerCLIReviewTests
  SpeakerCLIBinaryTests
  SpeakerCrossProcessTests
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
  AgentTerminalLaunchPlanTests
  AgentTerminalFolderPreparerTests
  ChatPageModeTests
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
  SpeakerNameChangeThreadTests
  SpeakerJournalPruneTests
  SpeakerPeopleFailedReadTests
  SpeakerIdentifierNameTests
  SpeakerBackfillLastReviewTests
  SpeakerSurfaceStateTests
  DictionaryConfigFileTests
  DictionaryApplyReportTests
  DictionaryExternalChangeTests
  DictionaryCLIReadTests
  DictionaryCLIWriteTests
  MuesliZoomStepTests
  MuesliZoomPersistenceTests
  ZoomPreviewBudgetTests
  ZoomMenuTests
  FeedbackWindowZoomTests
  GranolaGuideZoomTests
  AIBubbleZoomTests
  MuesliMetricsTests
  MuesliColorRolesTests
  MuesliModeStyleTests
  MuesliDarkOnlyAppearanceTests
  MuesliNeutralAccentTests
  MarkdownEditorZoomTests
  ZoomDashboardWindowTests
  ZoomSheetFitTests
  TimeTurnerFocusZoomTests
  SpeakerPickerKeyboardTests
  SpeakerPickerAddPersonTests
  WavWriterChannelTests
  MeetingRecordingChannelTests
  MeetingRecordingStereoWriterTests
  MeetingRecordingAACBitrateTests
  MeetingRecordingFormatDefaultTests
  StereoRecordingFullPassTests
  SpeakerRetranscriptionRoutesTests
  MeetingFullPassPolicyTests
  MeetingMicrophoneDeliveryTests
  MLXSpeechBackendTests
  MLXSpeechWiringTests
  UIPolishConventionTests
  MeetingNotesSwitchTests
  MeetingRegenerateUndoTests
  MeetingPlaybackModelTests
  SearchExcerptHighlightTests
  MeetingMarkMomentTests
  RecordingSideBySideTests
  MeetingNotesCheckboxTests
  TranscriptSpeakerRowTests
  TranscriptFindTests
  MeetingSearchTargetTests
  TranscriptPlayFromLineTests
  ScreenshotReferenceRenderTests
  MuesliListSelectionTests
  MuesliKeyRoutingTests
  MuesliActionPanelTests
  TodayOverviewTests
  MeetingsBottomEdgeTests
  MeetingDetailPrimaryActionTests
  MeetingDetailActionPanelTests
  MeetingDetailKeyTests
  MeetingDetailHeaderTests
  MeetingsComposerPanelTests
  MuesliActionPanelStateTests
  MeetingsListGapTests
  ActivityRowTests
  ActivityActionTests
  ActivityKeyTests
  ActivityHeaderTests
  GlobalSearchScopeTests
  GlobalSearchRowTests
  GlobalSearchActionTests
  SidebarSectionTests
  SidebarShortcutTests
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

# The Shortcuts actions of the app, one intent type name per line, as Metadata.appintents keys them.
# A change that adds an intent adds its name here.
readonly SHORTCUT_ACTIONS=(
  StartDictationIntent
  StopDictationIntent
  StartMeetingIntent
  StopMeetingIntent
  GetLastDictationIntent
  GetLastMeetingIntent
)

verify_shortcuts() {
  local app="$1" folder data actions name
  folder="${app}/Contents/Resources/Metadata.appintents"
  data="${folder}/extract.actionsdata"
  [[ -d "${folder}" ]] || die "no ${folder}, so the Shortcuts app would list no muesli action"
  [[ -f "${data}" ]] || die "no ${data}, so the Shortcuts app would list no muesli action"
  # Parse into a variable first, so a failing parser cannot look like an app with no action to miss.
  actions="$(python3 -c '
import json, sys
actions = json.load(open(sys.argv[1]))["actions"]
if not isinstance(actions, dict):
    sys.exit("actions is not a map")
print("\n".join(actions))
' "${data}")" || die "cannot read the actions in ${data}"
  [[ -n "${actions}" ]] || die "${data} holds no action"
  for name in "${SHORTCUT_ACTIONS[@]}"; do
    grep -qxF -- "${name}" <<< "${actions}" || die "Shortcuts action ${name} is missing from ${data}"
  done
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
  # Each setting the fork needs must be known to the binary, or the built app would ignore it.
  while IFS= read -r key; do
    # Read the binary directly: piping strings into grep -q dies of SIGPIPE under pipefail.
    grep -qaF -- "${key}" "${app}/Contents/MacOS/Muesli" || die "binary does not know setting ${key}"
  done < <(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))))' "${SETTINGS_FILE}")
  verify_markers "${app}" "${MARKERS_FILE}"
  verify_shortcuts "${app}"
  echo "ok    ${app}: signature, ${BUNDLE_ID}, no update feed, LocalVQE, fork settings, fork markers, Shortcuts metadata"
}

# ───────────────────────────────────────────────────────────────
# 3. COMMANDS
# ───────────────────────────────────────────────────────────────

cmd_status() {
  local url tag latest version team kind markers
  url="$(pin_get repository)"
  tag="$(pin_get tag)"
  # A failed listing must not end status, so an empty answer becomes the unknown line below.
  latest="$(latest_release_tag "${url}" 2>/dev/null)" || latest=""
  # Count in an assignment: a failure inside the echo would print a blank count and exit 0.
  markers="$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "${MARKERS_FILE}" 2>/dev/null)" \
    || die "cannot read the marker map ${MARKERS_FILE}"
  echo "base      ${tag} ($(pin_get commit | cut -c1-12)), tree is the source, ${markers} fork feature marker(s), $(remove_paths | wc -l | tr -d ' ') removed path(s)"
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
  local usage="usage: fork.sh repin [latest|<tag>] [--no-test] [--resume]"
  local arg target="" seen_target=0 no_test=0 resume=0
  local url old_tag old_commit base_commit target_commit work
  local dirty status last conflicts stuck saved_tree saved_tag today_tree
  local swift_list rewrite_list map ignored path number
  for arg in "$@"; do
    case "${arg}" in
      --no-test) no_test=1 ;;
      --resume) resume=1 ;;
      --*) refuse "unknown flag ${arg}. ${usage}" ;;
      *)
        (( seen_target == 0 )) || refuse "a second target ${arg}. ${usage}"
        seen_target=1
        target="${arg}"
        ;;
    esac
  done
  (( seen_target == 1 )) || target="latest"
  if [[ "${target}" != "latest" && ! "${target}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    refuse "not a release tag: ${target}. ${usage}"
  fi
  # The update replaces muesli-app as a whole, so uncommitted work would leave with the old tree.
  dirty="$(git -C "${SKILL_ROOT}" status --porcelain -- muesli-app)" \
    || die "git status failed in ${SKILL_ROOT}"
  [[ -z "${dirty}" ]] || refuse "muesli-app has uncommitted changes. Commit them first, so the merge has a base."
  url="$(pin_get repository)"
  old_tag="$(pin_get tag)"
  old_commit="$(pin_get commit)"
  if [[ "${target}" == "latest" ]]; then
    # A failed listing and a listing without a release tag both end the pipeline with a failure.
    target="$(latest_release_tag "${url}")" || die "no release tag vX.Y.Z found at ${url}. Check the network and retry."
  fi
  if [[ "${target}" == "${old_tag}" ]]; then
    echo "Already at ${old_tag}."
    return 0
  fi
  work="${CACHE}/repin-${target}"
  if (( resume == 1 )); then
    if [[ ! -f "${work}/report.txt" || ! -f "${work}/merge.done" || ! -d "${work}/tree" || ! -d "${work}/upstream" \
      || ! -f "${work}/app-tree" || ! -f "${work}/old-tag" || ! -f "${work}/delta-before.txt" ]]; then
      refuse "no finished rehearsal at ${work}. Run: fork.sh repin ${target}"
    fi
    saved_tree="$(cat "${work}/app-tree")" || die "cannot read ${work}/app-tree"
    saved_tag="$(cat "${work}/old-tag")" || die "cannot read ${work}/old-tag"
    today_tree="$(git -C "${SKILL_ROOT}" rev-parse "HEAD:./muesli-app")" \
      || die "cannot read HEAD:./muesli-app in ${SKILL_ROOT}"
    if [[ "${saved_tree}" != "${today_tree}" || "${saved_tag}" != "${old_tag}" ]]; then
      refuse "the tree changed since the rehearsal, so its base is stale. Run: fork.sh repin ${target} again"
    fi
    # A conflict record names a file the merge left markers in, and its fix may still be undone.
    stuck="$(cut -f1,4 "${work}/report.txt" | sed -n '/^conflict/p' | cut -f2 | sort -u \
      | while IFS= read -r path; do
          if [[ -f "${work}/tree/${path}" ]] && grep -q '^<<<<<<<' "${work}/tree/${path}"; then
            printf '%s\n' "${path}"
          fi
        done)" || die "cannot read the conflict records of ${work}/report.txt"
    if [[ -n "${stuck}" ]]; then
      echo "Conflict markers are still in these files:"
      printf '%s\n' "${stuck}"
      refuse "resolve them in ${work}/tree, then run: fork.sh repin ${target} --resume"
    fi
    print_unmarked "${work}"
  else
    # A person may have resolved conflicts in an earlier rehearsal, so none is ever deleted here.
    if [[ -e "${work}" ]]; then
      number=1
      while [[ -e "${work}.previous-${number}" ]]; do number=$((number + 1)); done
      mv "${work}" "${work}.previous-${number}"
      echo "== rehearsal: the earlier one is kept at ${work}.previous-${number}"
    fi
    mkdir -p "${work}"
    echo "== rehearse: ${old_tag} to ${target} in ${work}"
    if ! git -c advice.detachedHead=false clone -q --depth 1 --branch "${target}" "${url}" "${work}/upstream"; then
      die "cannot clone ${url} at ${target} into ${work}/upstream"
    fi
    if ! git -C "${work}/upstream" fetch -q --depth 1 origin tag "${old_tag}"; then
      die "cannot fetch the tag ${old_tag} of ${url} into the clone"
    fi
    base_commit="$(git -C "${work}/upstream" rev-parse "${old_tag}^{commit}")" \
      || die "cannot resolve ${old_tag} in the clone"
    [[ "${base_commit}" == "${old_commit}" ]] \
      || die "${old_tag} is ${base_commit} upstream but UPSTREAM.json pins ${old_commit}, so the tree holds no such base"
    if [[ -e "${work}/upstream/fork" ]]; then
      die "upstream ships its own fork/ folder, so the fork layer has to move out of the way first"
    fi
    rsync -a "${APP_SRC}/" "${work}/tree/"
    git -C "${SKILL_ROOT}" rev-parse "HEAD:./muesli-app" > "${work}/app-tree" \
      || die "cannot read HEAD:./muesli-app in ${SKILL_ROOT}"
    printf '%s\n' "${old_tag}" > "${work}/old-tag"
    # A later step rewrites the copy's delta list, so a second --resume would compare it with itself.
    cp "${work}/tree/fork/conversion/fork-delta.txt" "${work}/delta-before.txt"
    status=0
    python3 -I "${FORK_DIR}/conversion/upstream_merge.py" \
      --upstream "${work}/upstream" --base "${old_tag}" --target "${target}" \
      --tree "${work}/tree" --renames "${work}/tree/fork/conversion/renames.json" \
      --report "${work}/report.txt" > "${work}/merge.out" || status=$?
    cat "${work}/merge.out"
    last="$(tail -n 1 "${work}/merge.out")"
    if [[ ! "${last}" =~ ^merged= ]]; then
      die "the merge printed no summary line, so it did not run. See ${work}/merge.out"
    fi
    if [[ ! "${last}" =~ conflicts=([0-9]+) ]]; then
      die "the merge summary holds no conflict count: ${last}"
    fi
    conflicts="${BASH_REMATCH[1]}"
    if (( status == 0 )); then
      (( conflicts == 0 )) || die "the merge reported ${conflicts} conflicts but exited 0"
    elif (( status == 1 )); then
      (( conflicts > 0 )) || die "the merge exited 1 but reported no conflict"
    else
      die "the merge failed with status ${status}. See ${work}/merge.out"
    fi
    # The mark tells --resume that the merge finished rather than that it is still to run.
    printf '%s\n' "${target}" > "${work}/merge.done"
    cat "${work}/report.txt"
    if (( conflicts > 0 )); then
      print_unmarked "${work}"
      echo "Nothing in this repo changed."
      echo "Resolve the markers in ${work}/tree, then run: fork.sh repin ${target} --resume"
      exit 1
    fi
  fi
  # The added Swift files carry a header written here, so they read like the rest of the tree.
  swift_list="${work}/added-swift.txt"
  sed -n '/^added/p' "${work}/report.txt" | cut -f2 | sed -n '/\.swift$/p' | sort -u \
    | while IFS= read -r path; do
        if [[ -f "${work}/tree/${path}" ]]; then
          printf '%s\n' "${path}"
        fi
      done > "${swift_list}"
  if [[ -s "${swift_list}" ]]; then
    python3 -I "${FORK_DIR}/conversion/apply_mechanical.py" --repo "${work}/tree" \
      --files "${swift_list}" --renames "${work}/tree/fork/conversion/renames.json" \
      || die "apply_mechanical.py left the added Swift files without their header"
  fi
  # An upstream line names files the upstream way, so the tree names have to replace them.
  rewrite_list="${work}/rewrite-files.txt"
  sed -n '/^rewrite/p' "${work}/report.txt" | cut -f2 | sort -u \
    | while IFS= read -r path; do
        if [[ -f "${work}/tree/${path}" ]]; then
          printf '%s\n' "${work}/tree/${path}"
        fi
      done > "${rewrite_list}"
  map="${work}/renames-no-llm.json"
  python3 - "${work}/tree/fork/conversion/renames.json" "${map}" <<'PY'
import json, os, sys

source, dest = sys.argv[1:3]
# LLM.swift is also an outside library's name, so a rename of it would rewrite the library.
kept = {k: v for k, v in json.load(open(source)).items() if os.path.basename(k) != "LLM.swift"}
open(dest, "w").write(json.dumps(kept, indent=2) + "\n")
PY
  if [[ -s "${rewrite_list}" ]]; then
    python3 -I "${FORK_DIR}/conversion/kebab_names.py" rewrite "${map}" "${rewrite_list}" \
      || die "kebab_names.py left upstream names in the files upstream changed"
  fi
  # A merge that kept every upstream change differs from the new release only where the fork
  # already differed from the old one.
  status=0
  python3 -I "${FORK_DIR}/conversion/logic_diff.py" \
    --old-dir "${work}/upstream" --new-dir "${work}/tree" \
    --renames "${work}/tree/fork/conversion/renames.json" \
    --write "${work}/delta-after.txt" > /dev/null || status=$?
  (( status <= 1 )) || die "the delta check failed with status ${status}"
  status=0
  python3 -I "${FORK_DIR}/conversion/upstream_merge.py" fidelity \
    --expected "${work}/delta-before.txt" \
    --actual "${work}/delta-after.txt" \
    --report "${work}/report.txt" || status=$?
  (( status <= 1 )) || die "the fidelity check could not read its input in ${work}"
  (( status == 0 )) || die "an upstream change was lost or mangled in the files above. Fix them in ${work}/tree, then run: fork.sh repin ${target} --resume"
  # A conflict resolved by deleting a file leaves its map entry, and the next merge refuses one.
  python3 - "${work}/tree" <<'PY'
import json, os, sys

tree = sys.argv[1]
path = os.path.join(tree, "fork/conversion/renames.json")
renames = json.load(open(path))
kept = {k: v for k, v in renames.items() if os.path.lexists(os.path.join(tree, v))}
if len(kept) != len(renames):
    open(path, "w").write(json.dumps(kept, indent=2, ensure_ascii=False, sort_keys=True) + "\n")
PY
  target_commit="$(git -C "${work}/upstream" rev-parse "${target}^{commit}")" \
    || die "cannot resolve ${target} in the clone"
  python3 - "${work}/tree/fork/UPSTREAM.json" "${target}" "${target_commit}" <<'PY'
import datetime, json, sys

path, tag, commit = sys.argv[1:4]
pin = json.load(open(path))
pin["tag"] = tag
pin["commit"] = commit
pin["pinned_on"] = datetime.date.today().isoformat()
open(path, "w").write(json.dumps(pin, indent=2) + "\n")
PY
  cp "${work}/delta-after.txt" "${work}/tree/fork/conversion/fork-delta.txt"
  # The copy replaces muesli-app next, so the repo must still be the one the rehearsal started from.
  dirty="$(git -C "${SKILL_ROOT}" status --porcelain -- muesli-app)" \
    || die "git status failed in ${SKILL_ROOT}"
  today_tree="$(git -C "${SKILL_ROOT}" rev-parse "HEAD:./muesli-app")" \
    || die "cannot read HEAD:./muesli-app in ${SKILL_ROOT}"
  saved_tree="$(cat "${work}/app-tree")" || die "cannot read ${work}/app-tree"
  if [[ -n "${dirty}" || "${today_tree}" != "${saved_tree}" ]]; then
    die "muesli-app changed while the merge ran. The rehearsal is kept at ${work}."
  fi
  # Bash drops errexit inside a function that stands before ||, so a failed move would be passed
  # over. A subshell of its own keeps every step fatal and still lets this script explain.
  set +e
  (set -e; swap_tree "${work}/tree" "${APP_SRC}" "${work}/previous-tree")
  status=$?
  set -e
  (( status == 0 )) || die "cannot move the merged tree into muesli-app. The rehearsal is kept at ${work}. If muesli-app is missing, the old tree is at ${work}/previous-tree."
  echo "== repin: muesli-app moved from ${old_tag} to ${target}, the earlier tree is at ${work}/previous-tree"
  if (( no_test == 0 )); then
    # The same holds here: a failed copy into the build folder must not test the earlier source.
    set +e
    (set -e; run_tests)
    status=$?
    set -e
    (( status == 0 )) || die "tests failed. The update is in the working tree, and git status shows it."
  fi
  echo "Next:"
  echo "  python3 -I muesli-app/fork/conversion/convention_check.py muesli-app"
  echo "      counts the comment lines upstream brought"
  echo "  bash scripts/fork.sh build"
  echo "  quit Muesli, then: bash scripts/fork.sh install"
  echo "  commit muesli-app/"
  # Upstream tracks files its own .gitignore lists, so adding them here needs git add -f.
  status=0
  ignored="$(sed -n '/^added/p' "${work}/report.txt" | cut -f2 | sed 's#^#muesli-app/#' \
    | git -C "${SKILL_ROOT}" check-ignore --no-index --stdin)" || status=$?
  (( status <= 1 )) || die "git check-ignore failed with status ${status}"
  if [[ -n "${ignored}" ]]; then
    echo "Upstream tracks these files, but the .gitignore of this repo ignores them:"
    printf '%s\n' "${ignored}"
    echo "Stage them with: git add -f <path>"
  fi
}

cmd_build() {
  local identity libdir xcconfig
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
  # Two kinds of file stop the Xcode build. Xcode would copy both READMEs of the app shell folder to
  # one Resources/README.md. The .metal files need the Metal Toolchain, which Xcode does not include.
  # Without them the app carries no MLX shader library, as a SwiftPM build carries none.
  xcconfig="${CACHE}/xcodebuild.xcconfig"
  echo 'EXCLUDED_SOURCE_FILE_NAMES = *.metal */muesli-native-app-shell/*.md' > "${xcconfig}"
  echo "== build: release, signed locally, to ${STAGE_DIR}"
  # Local signing keeps a stable identity, so macOS permission grants survive rebuilds.
  # The xcodebuild path needs xcodegen and full Xcode. It is the only path that makes Metadata.appintents, which the Shortcuts app needs to find the actions.
  # SwiftTerm, the terminal of the Agent terminal, ships a build tool plugin that reads git state and writes
  # two generated Swift files. xcodebuild stops at a package plugin it was not told to trust, so this build trusts
  # the plugins of its packages. SwiftPM builds and the gate run that plugin without asking.
  MUESLI_TRUST_PACKAGE_PLUGINS=1 \
  MUESLI_INSTALL_DIR="${STAGE_DIR}" \
  MUESLI_USE_XCODE_BUILD=1 \
  MUESLI_XCODEBUILD_DERIVED_DATA="${CACHE}/xcodebuild/release" \
  XCODE_XCCONFIG_FILE="${xcconfig}" \
  MUESLI_SKIP_SIGN=1 \
  MUESLI_SIGN_IDENTITY="${identity}" \
  MUESLI_ENTITLEMENTS="${BUILD_SRC}/scripts/MuesliLocalOnly.entitlements" \
  MUESLI_LOCALVQE_LIB_DIR="${libdir}" \
  MUESLI_REQUIRE_LOCALVQE=1 \
  MUESLI_SPARKLE_FEED_URL="" \
  MUESLI_SWIFTPM_SCRATCH_PATH="${CACHE}/spm/release" \
    "${BUILD_SRC}/scripts/build_native_app.sh" release
  # Xcode registers its throwaway app with macOS, which then knows the same actions a second time.
  # An incremental build registers nothing, and unregistering an unknown app exits non-zero.
  "${LSREGISTER}" -u "${CACHE}/xcodebuild/release/Build/Products/Release/Muesli.app" >/dev/null 2>&1 || true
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
