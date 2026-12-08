---
title: "Anonymous analytics opt-out"
description: "The Disable anonymous analytics setting stops anonymous usage and error events from being sent to TelemetryDeck."
trigger_phrases:
  - "anonymous analytics opt-out"
  - "disable anonymous analytics"
  - "telemetry opt out"
  - "anonymous analytics"
version: 1.0.0.0
---

# Anonymous analytics opt-out

## 1. OVERVIEW

The Disable anonymous analytics setting stops anonymous usage and error events from being sent to TelemetryDeck.

The user meets the setting in the Privacy section of the "About" screen. The setting applies immediately on this Mac.

---

## 2. HOW IT WORKS

`ProductAnalytics` creates a `ProductAnalyticsEmitter` whose consent closure reads `MuesliTelemetry.privacy.consentToken`. Events use the finite `AnalyticsFeature`, `AnalyticsOutcome` and `AnalyticsField` types. `AnalyticsModel.catalog` keeps provider and model names inside its code-owned catalogs.

The "Disable anonymous analytics" toggle calls `setAnonymousAnalyticsDisabled`, which calls `MuesliTelemetry.setDisabled`. `TelemetryPrivacyGate` stores `muesli.disableAnonymousAnalytics` in UserDefaults and rotates `muesli.analyticsConsentGeneration` on each transition. Queued events that hold an old consent token are dropped.

`MuesliTelemetry` sets `analyticsDisabled` on the SDK configuration. Its dedicated `URLSession` passes uploads through `TelemetryPrivacyProtocol`, which removes suppressed batches and acknowledges them locally without a network request.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/product-analytics.swift` | Shared | line 105: ProductAnalytics declares the emitter, events and consent checks |
| `native/muesli-native/sources/muesli-native-app/telemetry-privacy.swift` | Shared | line 11: TelemetryPrivacyGate holds the opt-out preference and filters uploads |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 38: anonymousAnalyticsDefinition defines the setting and its apply action |
| `native/muesli-native/sources/muesli-native-app/product-analytics-models.swift` | Shared | line 23: catalog sanitizes provider and model names |
| `native/muesli-native/sources/muesli-native-app/about-view.swift` | Handler | Renders the setting in the Privacy section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/product-analytics-tests.swift` | Automated test | Covers consent-scoped emission, saturation and finite fields |
| `native/muesli-native/tests/muesli-tests/product-analytics-model-tests.swift` | Automated test | Checks model catalog sanitization |
| `native/muesli-native/tests/muesli-tests/telemetry-privacy-tests.swift` | Automated test | Covers the opt-out gate, generation rotation and transport filtering |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/analytics-opt-out.md`
- Origin: upstream

Related references:
- [privacy-mode.md](privacy-mode.md) - Controls local content retention
- [diagnostics.md](diagnostics.md) - Sends diagnostic failure reports
