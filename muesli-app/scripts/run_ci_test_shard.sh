#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: RUN CI TEST SHARD
# ───────────────────────────────────────────────────────────────
set -euo pipefail

# Benchmarks may narrow the test target locally, but CI shards must see every test.
unset MUESLI_CLEANUP_EVALUATION_ONLY

# 1. ARGUMENT PARSING
list_filters=false
if [[ "${1:-}" == "--list-filters" ]]; then
  list_filters=true
  shard="${2:-}"
else
  shard="${1:-}"
fi

if [[ -z "${shard}" ]]; then
  echo "usage: $0 [--list-filters] <core|dictation-transcription|meetings>" >&2
  exit 2
fi

# 2. SHARD FILTERS
case "${shard}" in
  core)
    filters=(
      ConfigStoreTests
      CredentialMigrationTests
      TimeTurnerPauseStateTests
      TimeTurnerRecapTests
      TimeTurnerRecapSourceTests
      MuesliHistorySkillTests
      VisualMemoryStoreTests
      InsightsTests
      DictationStoreTests
      GlobalSearchTests
      GlobalSearchWorkerTests
      GlobalSearchPresentationTests
      GranolaImportTests
      ComputerUseSettingsTests
      ComputerUseLocalPlannerTests
      ComputerUseLocalPlannerBenchmarkTests
      ComputerUseExecutorTests
      ComputerUseObservationCaptureTests
      ComputerUseObservationTests
      ComputerUsePlannerModelTests
      ComputerUsePlannerRequestTests
      ComputerUsePlannerResponseTests
      ComputerUsePlannerRuntimeTests
      ComputerUseRunDiagnosticsTests
      ComputerUseToolRegistryTests
      ComputerUseTraceFormatterTests
      MuesliCKSyncEngineTests
      MuesliCLITests
      CapturesCLITests
      ChatGPTAuthTests
      ChatGPTResponsesTransportTests
      ChatGPTTokenStorageTests
      OpenRouterAuthTests
      SettingsPermissionRefreshReasonTests
      InteractionPermissionMonitorTests
      PermissionRestartRecoveryTests
      AccessibilityPermissionGuideTests
      DictationTestLifecycleTests
      OnboardingFlowTests
      OnboardingProgressTests
      FloatingIndicatorVisibilityTests
      FloatingIndicatorPointerInteractionTests
      IndicatorFrameSizeTests
      RecordingIndicatorStyleTests
      WindowAppearanceTests
      MuesliColorRolesTests
      MuesliModeStyleTests
      MuesliDarkOnlyAppearanceTests
      MuesliNeutralAccentTests
      OpenAILogoShapeTests
      StandardMenuShortcutTests
      MuesliListSelectionTests
      MuesliKeyRoutingTests
      MuesliActionPanelTests
      ZoomMenuTests
      ZoomDashboardWindowTests
      FeedbackWindowZoomTests
      GranolaGuideZoomTests
      AIBubbleZoomTests
      ZoomSheetFitTests
      TimeTurnerFocusZoomTests
      SpeakerPickerKeyboardTests
      SpeakerPickerAddPersonTests
      MuesliZoomStepTests
      MuesliZoomPersistenceTests
      ZoomPreviewBudgetTests
      MuesliMetricsTests
      MarkdownEditorZoomTests
      MuesliZoomGlobalTests
      FeedbackCaptureInkTests
      FeedbackCaptureInkOverlayTests
      FeedbackCaptureInkPersistenceTests
      FeedbackCaptureInkExportTests
      FeedbackCaptureInkInputTests
      FeedbackCaptureEventsTests
      FeedbackCaptureContextTests
      FeedbackCaptureInputTests
      FeedbackCaptureRendererTests
      FeedbackCaptureStoreTests
      FeedbackCaptureLifecycleTests
      FeedbackCaptureFinalizerTests
      FeedbackCapturePillTests
      LocalStorageUsageTests
      MeetingVideoStoreTests
      MeetingVideoAudioTests
      MeetingChunkCollectorTests
      AppConfigTests
      RecordingUXTests
      CGPointCodableTests
      UpdateFailureGuidanceTests
      WordCountTests
      DictationWordAnalyticsTests
      ContentPrivacyTests
      TelemetryPrivacyTests
      ProductAnalyticsTests
      ProductAnalyticsModelTests
      DictionaryFileOperationsTests
      CustomWordDictionaryTests
      ModelDownloadCoordinatorTests
      BodhanBackendTests
      BodhanArtifactValidationTests
      BodhanLifecycleTests
      DictationBackendPreparationTests
      BufferedTranscriptionBackendIntegrationTests
      ContributionMilestoneTests
      CotypistShaperTests
      CotypistHistoryTests
      CotypistSetupGuideLayoutTests
      CotypistModelComparisonTests
    )
    ;;
  dictation-transcription)
    filters=(
      NotchIndicatorTests
      FeedbackCaptureTranscriptTests
      FeedbackCaptureContextFinalizerTests
      MedASRTests
      MedASRPreparationTests
      MedASRIntegrationTests
      AppScopedDictationRecorderTests
      DictationDevFaultTests
      DictationCaptureHealthTests
      DictationStartupWatchdogTests
      DictationAudioSessionManagerTests
      RouteAwareDictationRecorderTests
      DictationStreamingRecoveryIntegrationTests
      DictationRecoveryTests
      FluidAudioTranscriberTests
      BufferedTranscriptionSessionTests
      BufferedTranscriptionContinuityTests
      BufferedAdapterConfidenceTests
      BufferedDictationFinalizerTests
      BufferedDictationRecoveryTests
      BufferedDictationPreviewDeliveryTests
      LiveDictationTextTargetTests
      LiveDictationKeyboardInputTests
      LiveDictationFinalPasteTests
      WhisperPreviewSegmentSeekerTests
      WhisperPreviewPresentationTests
      BufferedLiveTranscriptionPolicyTests
      FluidAudioModelLoadTests
      ModelLibraryPreparationTests
      ParakeetModelPreparationTests
      Phonon25IntegrationTests
      AppleSpeechAnalyzerBackendTests
      BackendCoverageTests
      CleanupFormattingTests
      CleanupFormattingReplayTests
      MuesliCleanupV2Tests
      ManagedCleanupV12Tests
      CleanupMLXEvaluationTests
      CleanupModelUpdateTests
      QwenMLXDownloadTests
      GemmaAudioEvaluationTests
      GemmaAudioEndToEndTests
      GemmaMTPEvaluationTests
      GemmaNativeAudioTests
      LLMGenerationLimitTests
      FillerWordFilterTests
      JaroWinklerTests
      CustomWordMatcherApplyTests
      StreamingDictationControllerTests
      DeltaPasteTests
      TranscriptAccumulationTests
      StreamingDictationControllerLifecycleTests
      DictationAttributionPolicyTests
      NemotronDictationModePolicyTests
      Nemotron35StreamStateTests
      Nemotron35BackendMetadataTests
      Nemotron35LanguageTests
      WhisperKitLanguageTests
      SpeechSegmentTests
      SpeechTranscriptionResultTests
      TranscriptionCoordinatorTests
      TranscriptionEngineArtifactsFilterTests
      DiarizerRuntimePolicyTests
      DiarizerPreloadDiagnosticsTests
      DiarizerPreloadCoordinationTests
      PasteControllerTests
      PasteShortcutTests
      DictationPasteSpacingPolicyTests
      DictationPasteSpacingTests
      DictationAppFormattingTests
      QuillAssistantTests
      QuilTransformationTests
      QuilAvailabilityGateTests
      QuilDirectAudioTests
      BackendOptionTests
      OpenAIDictationProviderTests
      OpenRouterTranscriptionClientTests
      SummaryModelPresetTests
      HotkeyMonitorTests
      PushToTalkEnablementPolicyTests
      ShortcutFeatureEnablementPolicyTests
      InteractiveAudioSessionOwnershipTests
      DictationStateTests
      HotkeyConfigTests
      HotkeyShortcutRecorderTests
      DictationStateIdleTests
      DictationCorrectionMonitorTests
      DictionaryCorrectionSubstitutionTests
      Nemotron35ModelStoreTests
      NemotronWavLoaderTests
    )
    ;;
  meetings)
    filters=(
      BrowserMeetingActivityCollectorTests
      BufferedMeetingPartialEngineTests
      BufferedMicrophoneCaptureTests
      MeetingMicrophoneDeliveryTests
      StreamingMicRecorderBufferTests
      AudioAttributionServiceTests
      CameraActivityMonitorTests
      MicrophoneActivityMonitorTests
      AudioFileImportControllerTests
      MeetingHookIntegrationTests
      MeetingCaptureLifecycleTests
      AudioQueueInputRecorderTests
      FallbackStreamingDictationRecorderTests
      MeetingCaptureShutdownTests
      ShutdownDeadlineTests
      MeetingMonitoringModePolicyTests
      MeetingNotificationControllerTests
      MeetingAutoStopPolicyTests
      MeetingCandidateResolverTests
      MeetingAudioRecoveryDeadlinesTests
      MeetingSignalRefreshPolicyTests
      MeetingMicRecoveryCoordinatorTests
      MeetingMicHealthTrackerTests
      MeetingSystemAudioWatchdogTests
      CoreAudioSystemRecorderTests
      AudioGraphExceptionBridgeTests
      DictationAudioGraphExceptionTests
      DiagnosticIncidentTests
      DictationAudioRouteControllerTests
      MeetingContactIdentityTests
      MeetingContactResolverTests
      MeetingDetectorTests
      MeetingParticipantStoreTests
      MeetingProcessingStageTests
      MeetingRecordingWriterTests
      MeetingRecordingTranscriberTests
      MeetingResumePolicyTests
      MeetingStreamingPartialSessionTests
      MeetingFollowUpPolicyTests
      MeetingFollowUpThreadTests
      MeetingFollowUpSummaryPromptTests
      CustomLLMAPIKeyResolutionTests
      CustomLLMHeaderPropagationTests
      CustomLLMRequestHeadersTests
      SettingsModelFieldTests
      MeetingSummaryClientTests
      MeetingChatStoreTests
      GemmaMeetingChatTests
      LocalChatToolTests
      ChatPDFProcessingTests
      ChatAttachmentTests
      MeetingChatRetrievalTests
      MeetingChatClientTests
      MeetingChatContextBudgetTests
      MeetingChatNativeBudgetTests
      MuesliTaskRunnerTests
      MeetingChatNavigationTests
      MeetingChatExporterTests
      MeetingChatNotesActionTests
      MeetingChatReviewTests
      MeetingChatHistoryLoadingTests
      MeetingChatPresentationTests
      MuesliTypographyTests
      MeetingChatSourceGroupingTests
      ClaudeCodeSummarizerTests
      MeetingsNavigationTests
      MeetingTranscriptionSelectionObservationTests
      MeetingBrowserLogicTests
      TodayOverviewTests
      MeetingsBottomEdgeTests
      MeetingNotesInlineMarkdownTests
      TranscriptFormatterTests
      TranscriptReconcilerTests
      SpeakerAttributionTests
      MeetingSummaryBackendTests
      MeetingResummarizationPolicyTests
      MeetingTemplateResolutionTests
      MeetingTemplatesDefaultFallbackTests
      RouteAwareMeetingMicRecorderTests
      CalendarEventQueryTests
      CalendarMonitorLifecycleTests
      CalendarPermissionStateTests
      DisabledCalendarFilterTests
      GoogleCalendarTests
      MeetingTitleLayoutTests
    )
    ;;
  *)
    echo "unknown shard: ${shard}" >&2
    exit 2
    ;;
esac

# 3. TEST ARGUMENTS
if [[ "${list_filters}" == true ]]; then
  printf '%s\n' "${filters[@]}"
  exit 0
fi

build_args=(--package-path native/muesli-native --build-system native)
if [[ -n "${MUESLI_SWIFTPM_SCRATCH_PATH:-}" ]]; then
  build_args+=(--scratch-path "${MUESLI_SWIFTPM_SCRATCH_PATH}")
fi
args=("${build_args[@]}")
if [[ "${shard}" == meetings || "${shard}" == dictation-transcription ]]; then
  # Hundreds of concurrent cases can starve caption tasks and diarizer preload
  # coordination, including their setup handshakes, on small runners. Serialize
  # cases while preserving concurrency exercised inside each test, rather than
  # weakening their deadlines or changing production QoS.
  args+=(--no-parallel)
fi
for filter in "${filters[@]}"; do
  args+=(--filter "${filter}")
done

# 4. BUILD AND TEST
echo "Running ${shard} shard with ${#filters[@]} filters"
# Nested Swift Testing bundles do not consistently discover MLX's resource
# bundle. Build first, then supply the actual compiled library to GPU tests.
swift build "${build_args[@]}" --build-tests
bin_path="$(swift build "${build_args[@]}" --show-bin-path)"
metallib="$(find "${bin_path}" -path '*mlx-swift_Cmlx.bundle/*' -name default.metallib -print -quit)"
if [[ -z "${metallib}" || ! -f "${metallib}" ]]; then
  scratch="${MUESLI_SWIFTPM_SCRATCH_PATH:-.build}"
  if [[ "$scratch" != /* ]]; then
    scratch="$PWD/native/muesli-native/$scratch"
  fi
  metallib="$bin_path/muesli-test.metallib"
  bash scripts/build_mlx_test_metallib.sh "$scratch/checkouts/mlx-swift" "$metallib"
fi
export MUESLI_MLX_EVAL_METALLIB="${metallib}"
swift test "${args[@]}" --skip-build

# 5. SHARD SPECIFIC CHECKS
if [[ "${shard}" == core ]]; then
  # These suites change the process-wide zoom, so they run alone after the parallel run, where
  # they would race every pixel and size assertion that expects actual size. Their dashboard
  # pages scan folders under the home directory, so they run against an empty synthetic home.
  zoom_home="$(mktemp -d)"
  zoom_status=0
  CFFIXED_USER_HOME="${zoom_home}" MUESLI_ZOOM_GLOBAL_TESTS=1 \
    swift test "${build_args[@]}" --skip-build --filter MuesliZoomGlobalTests || zoom_status=$?
  # The folder goes whether the run passed or failed; set -e would otherwise leave it behind.
  rm -rf "${zoom_home}"
  if [[ "${zoom_status}" -ne 0 ]]; then
    exit "${zoom_status}"
  fi
fi
if [[ "${shard}" == meetings ]]; then
  python3 scripts/test_meeting_video_encoding.py
fi
